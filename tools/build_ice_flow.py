"""Rebuild approved B12 ice formation atlas from user Flow video.
Usage: python tools/build_ice_flow.py /path/to/source.mp4
FFmpeg, NumPy and Pillow; offline only.
"""
from pathlib import Path
import subprocess
import sys
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
W, H = 1280, 720
SIZE, PITCH, COLS = 240, 244, 8
# Keep physical formation, shorten stable interval, retain early shatter.
# Explicit source 24fps indices: 10 formation, 13 stable, 9 fracture.
indices = np.rint(np.concatenate([
    np.linspace(0, 48, 10),
    np.linspace(53, 132, 13),
    np.linspace(134, 148, 9),
])).astype(int)
raw = subprocess.check_output([
    'ffmpeg', '-v', 'error', '-i', sys.argv[1], '-an', '-frames:v', str(indices[-1]+1),
    '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'])
raw_frames = np.frombuffer(raw, np.uint8).reshape(-1, H, W, 3)
assert len(raw_frames) == indices[-1]+1
atlas = Image.new('RGBA', (COLS*PITCH, 4*PITCH))
yy, xx = np.indices((SIZE, SIZE))
rad = np.hypot(xx-119.5, yy-119.5) / (SIZE/2.48)
rim = np.clip((1.22-rad)/.16, 0, 1)
rim = rim*rim*(3-2*rim)
for i, n in enumerate(indices):
    rgb = raw_frames[n].astype(np.float32)
    bg = np.median(np.concatenate([
        rgb[:24,:24].reshape(-1,3), rgb[:24,-24:].reshape(-1,3),
        rgb[-24:,:24].reshape(-1,3), rgb[-24:,-24:].reshape(-1,3)]), axis=0)
    r,g,b = rgb.transpose(2,0,1)
    a = 1 - (np.minimum(r,b)-g)/max(1,min(bg[0],bg[2])-bg[1])
    a = np.clip((a-.08)/.92,0,1)
    a[a<.025] = 0
    color = np.clip((rgb-(1-a[:,:,None])*bg)/np.maximum(a[:,:,None],.025),0,255)
    color[:,:,0] = np.minimum(color[:,:,0],color[:,:,1]*1.04+5)
    color[:,:,2] = np.minimum(color[:,:,2],color[:,:,1]*1.42+12)
    # Fixed crop and camera anchor; gently limit scattered particles outside
    # the existing world-space footprint. Resize each premultiplied channel
    # separately to avoid Pillow doing an additional RGBA premultiplication.
    box=(180,45,1100,675)
    pm=np.dstack([color*a[:,:,None],a*255]).round().astype(np.uint8)
    resized=np.stack([np.asarray(Image.fromarray(pm[:,:,j]).crop(box).resize((SIZE,SIZE),Image.Resampling.LANCZOS)) for j in range(4)],axis=2).astype(np.float32)
    alpha=resized[:,:,3]/255
    resized[:,:,:3]=np.clip(resized[:,:,:3]/np.maximum(alpha[:,:,None],.004),0,255)
    resized[:,:,0]=np.minimum(resized[:,:,0],resized[:,:,1]*1.04+5)
    resized[:,:,2]=np.minimum(resized[:,:,2],resized[:,:,1]*1.42+12)
    # Low-alpha vapor should be cool neutral frost, not green screen spill.
    vapor=np.clip((.40-alpha)/.30,0,1)
    resized[:,:,0]=np.maximum(resized[:,:,0],resized[:,:,1]*.75*vapor)
    resized[:,:,2]=np.maximum(resized[:,:,2],resized[:,:,1])
    # Suppress the faint wide generated background haze; keep distinct frost and particles.
    haze=np.clip((alpha-.06)/.22,0,1)
    resized[:,:,3]*=rim*haze
    arr=resized.round().astype(np.uint8)
    arr[arr[:,:,3]<3]=0
    atlas.paste(Image.fromarray(arr),(i%COLS*PITCH+2,i//COLS*PITCH+2))
path=ROOT/'game/assets/sprites/ice_evolved_flow_frames.png'
atlas.save(path,optimize=True)
print(f'{len(indices)} frames, source indices {indices.tolist()}, {atlas.size}, {path.stat().st_size} bytes, RGBA8 {atlas.width*atlas.height*4/1024**2:.2f} MiB')
