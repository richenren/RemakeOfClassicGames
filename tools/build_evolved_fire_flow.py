"""Rebuild approved C2-B eight-talisman fire asset from user Flow MP4 or 95 extracted 12fps PNGs.
Usage: python tools/build_evolved_fire_flow.py /path/to/source.mp4
Requires FFmpeg, Pillow, NumPy. Offline only; no video decode in game.
"""
from pathlib import Path
from PIL import Image, ImageFilter
import numpy as np
import json
import sys, subprocess, tempfile
root=Path(__file__).resolve().parents[1]
source=Path(sys.argv[1]).resolve()
tmp=tempfile.TemporaryDirectory()
if source.is_file():
    subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-i',str(source),'-vf','fps=12','-start_number','0',str(Path(tmp.name)/'%03d.png')],check=True)
    fs=sorted(Path(tmp.name).glob('*.png'))
else:
    fs=sorted(source.glob('*.png'))
assert len(fs)==95, f'Expected 95 frames, got {len(fs)}'
W=256; P=260; cols=6
yy,xx=np.indices((W,W));rad=np.hypot(xx-127.5,yy-127.5)/(W/2.44)
# Keep the damage footprint and interior. Only feather extraneous wisps outside 1.08r.
rim=np.clip((1.22-rad)/0.14,0,1);rim=rim*rim*(3-2*rim)
def keyed(f):
    rgb=np.asarray(Image.open(f).convert('RGB'),dtype=np.float32)
    bg=np.median(np.concatenate([rgb[:24,:24].reshape(-1,3),rgb[:24,-24:].reshape(-1,3),rgb[-24:,:24].reshape(-1,3),rgb[-24:,-24:].reshape(-1,3)]),axis=0)
    ex=rgb[:,:,2]-np.maximum(rgb[:,:,0],rgb[:,:,1])
    a=np.clip(1-ex/max(bg[2]-max(bg[:2]),1),0,1)
    a=np.clip((a-0.035)/.965,0,1)
    a*=np.clip((np.maximum(rgb[:,:,0],rgb[:,:,1])/np.maximum(rgb[:,:,2],1)-0.25)/0.25,0,1)
    a[a<.025]=0
    u=np.clip((rgb-(1-a[:,:,None])*bg)/np.maximum(a[:,:,None],.025),0,255)
    u[:,:,2]=np.minimum(u[:,:,2],u[:,:,1]*.94+6);u[a==0]=0
    rgba=np.concatenate([u,np.rint(a[:,:,None]*255)],axis=2).astype('uint8')
    # Fixed projection normalization to the actual 2D circular hit range; no per-frame bbox breathing.
    im=Image.fromarray(rgba).crop((210,0,1070,720)).resize((W,W),Image.Resampling.LANCZOS)
    arr=np.array(im);arr[:,:,3]=np.rint(arr[:,:,3]*rim).astype('uint8');arr[arr[:,:,3]==0,:3]=0
    return arr
frames=[keyed(f) for f in fs]
def premul(a):
    f=a.astype('float32')/255;f[:,:,:3]*=f[:,:,3,None];return f
def blend(a,b,t):
    f=premul(a)*(1-t)+premul(b)*t;f[:,:,:3]/=np.maximum(f[:,:,3,None],1e-4)
    return np.rint(np.clip(f,0,1)*255).astype('uint8')
# Compare candidate 23-frame stable segments on softly blurred premultiplied brightness.
lo=30; hi=95; loop=20; overlap=3
small=[np.asarray(Image.fromarray(np.uint8(np.clip(premul(a)*255,0,255))).resize((64,64)).filter(ImageFilter.GaussianBlur(1)),dtype=np.float32) for a in frames]
def distance(a,b):return float(np.mean(np.abs(a-b)))
start=min(range(lo,hi-loop-overlap+1),key=lambda i:sum(distance(small[i+j],small[i+loop+j]) for j in range(overlap)))
# Sequence start+3 ... start+22, crossfade last 3 with start..start+2 (then seamless to start+3).
seq=[frames[i].copy() for i in range(start+overlap,start+loop+overlap)]
for j in range(overlap): seq[-overlap+j]=blend(seq[-overlap+j],frames[start+j],(j+1)/overlap)
# Ten cells preserve the inward ignition choreography (source 0–2.5s compressed
# to 0.833s); a two-cell transition ends on the actual loop entry.
intro=[frames[i] for i in [0,4,8,12,16,20,24,28]]
intro.extend([blend(frames[30],seq[0],.45),blend(frames[31],seq[0],.85)])
all_frames=intro+seq
atlas=Image.new('RGBA',(cols*P,5*P))
for i,a in enumerate(all_frames):
    atlas.paste(Image.fromarray(a),(i%cols*P+2,i//cols*P+2))
path=root/'game/assets/sprites/fire_evolved_flow_frames.png'; atlas.save(path,optimize=True)
coverage=[float((a[:,:,3][rad<=1]>25).mean()) for a in seq]
strong=[float((a[:,:,3][rad<=.85]>115).mean()) for a in seq]
pre=[premul(a) for a in seq]
adj=[distance(pre[i],pre[(i+1)%len(seq)]) for i in range(len(seq))]
meta=dict(source_duration=7.93,source_fps=12,source_start=start/12,source_end=(start+loop+overlap-1)/12,loop_fps=12,loop_frames=loop,intro_frames=10,intro_fps=12,loop_length=loop/12,atlas_size=atlas.size,rgba8_MiB=atlas.width*atlas.height*4/1024**2,coverage_min=min(coverage),coverage_max=max(coverage),core_coverage_min=min(strong),loop_seam_mae=adj[-1],adjacent_mae_median=float(np.median(adj)),disk_bytes=path.stat().st_size)
print(json.dumps(meta,indent=2))
