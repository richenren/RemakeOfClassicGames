"""Build the approved Flow atlas, transparent icon and coarse heat masks from keyed frames.
Usage: python tools/build_wood_fire_flow.py /path/to/keyed-or-source.mp4
Requires Pillow and numpy (and FFmpeg for MP4 input). The original MP4 is not a game runtime dependency.
"""
from pathlib import Path
import sys
import subprocess
import tempfile
import numpy as np
from PIL import Image

frames = Path(sys.argv[1])
out = Path(__file__).resolve().parents[1] / "game/assets/sprites/ultimate"
def key_frame(im):
    rgb = np.asarray(im.convert("RGB"), dtype=np.float32)
    corners = np.concatenate([rgb[:24,:24].reshape(-1,3), rgb[:24,-24:].reshape(-1,3),
                              rgb[-24:,:24].reshape(-1,3), rgb[-24:,-24:].reshape(-1,3)])
    bg = np.median(corners,axis=0)
    excess = rgb[:,:,2]-np.maximum(rgb[:,:,0],rgb[:,:,1])
    a = np.clip(1-excess/max(bg[2]-max(bg[:2]),1),0,1)
    a = np.clip((a-0.035)/0.965,0,1)
    ratio = np.maximum(rgb[:,:,0],rgb[:,:,1])/np.maximum(rgb[:,:,2],1)
    a *= np.clip((ratio-0.25)/0.25,0,1)
    a[a<0.025] = 0
    unmix = np.clip((rgb-(1-a[:,:,None])*bg)/np.maximum(a[:,:,None],0.025),0,255)
    unmix[:,:,2] = np.minimum(unmix[:,:,2],unmix[:,:,1]*0.94+6)
    unmix[a==0] = 0
    rgba=np.concatenate([unmix,np.rint(a[:,:,None]*255)],axis=2).astype("uint8")
    return Image.fromarray(rgba).resize((384,216),Image.Resampling.LANCZOS)

if frames.is_file():
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ffmpeg","-hide_banner","-loglevel","error","-i",str(frames),
                        "-vf","fps=6","-start_number","0",str(Path(tmp)/"%03d.png")],check=True)
        raw = sorted(Path(tmp).glob("*.png"))
        assert len(raw) == 48, f"Expected 48 source frames, got {len(raw)}"
        images = [key_frame(Image.open(f)) for f in raw]
else:
    images = [Image.open(frames / f"{i:03}.png").convert("RGBA") for i in range(48)]
atlas = Image.new("RGBA", (3104,1320))
for i, im in enumerate(images):
    assert im.size == (384,216)
    # Ease pixels at the source crop edge; cannot reconstruct missing flames.
    a = np.array(im)
    y,x=np.indices((216,384))
    feather = np.minimum.reduce([x,383-x,y,215-y]).clip(0,5)/5
    a[:,:,3] = np.rint(a[:,:,3]*feather).astype(np.uint8)
    images[i] = Image.fromarray(a)
    atlas.paste(images[i], (i%8*388+2,i//8*220+2))
atlas.save(out / "fusion_wood_fire_atlas.png", optimize=True)
icon = images[28].copy()
icon.thumbnail((246,246), Image.Resampling.LANCZOS)
canvas = Image.new("RGBA",(256,256))
canvas.paste(icon,((256-icon.width)//2,(256-icon.height)//2))
canvas.save(out / "fusion_wood_fire_icon.webp", lossless=True)
# At each damage pulse, use the actual warm, luminous fire pixels from that frame.
# Each cell covers 12x12 source pixels; require >=8 sufficiently opaque hot pixels.
# First 2 pulses are additionally limited to an expanding radius from the ignition core.
rows = []
for frame,radius in [(15,7),(23,11),(32,99)]:
    a=np.array(images[frame],dtype=np.int16)
    hot=(a[:,:,3]>100)&(a[:,:,0]>155)&(a[:,:,1]>55)&(a[:,:,0]-a[:,:,2]>70)
    tiles=hot.reshape(18,12,32,12).sum(axis=(1,3))>=8
    yy,xx=np.indices(tiles.shape)
    tiles &= ((xx-15.5)**2+(yy-8.5)**2)<=radius**2
    print("frame",frame,"cells",tiles.sum())
    rows.append([sum(int(bit)<<i for i,bit in enumerate(row)) for row in tiles])
script = out.parents[2] / "scripts/fusion_wood_fire_heat.gd"
script.write_text("extends RefCounted\n## Generated from approved Flow frames 15, 23, 32; 32x18 tiles.\nconst ROWS := [\n" + "".join("\t"+str(row)+",\n" for row in rows) + "]\n")
