"""Approved single Flow MP4 -> fixed transparent frame atlases (offline only).
Usage: python tools/build_fire_ultimate_flow.py /path/to/Fire_tornado_skill_animation.mp4
Requires ffmpeg, Pillow, NumPy. All 190 source frames retained; no interpolation or cuts.
"""
from pathlib import Path
import sys, subprocess
from PIL import Image
import numpy as np
root=Path(__file__).resolve().parents[1]
src=Path(sys.argv[1]).resolve()
W=192; STRIDE=196; COLS=8; ROWS=5; PER_PAGE=38
out=root/'game/assets/sprites/ultimate'
proc=subprocess.Popen(['ffmpeg','-hide_banner','-loglevel','error','-i',str(src),'-map','0:v:0','-f','rawvideo','-pix_fmt','rgb24','-'],stdout=subprocess.PIPE)
atlas=None
for i in range(190):
    data=proc.stdout.read(1280*720*3)
    assert len(data)==1280*720*3, f'Source ended at {i}'
    rgb=np.frombuffer(data,np.uint8).reshape(720,1280,3).astype(np.float32)
    bg=np.median(np.concatenate([rgb[:24,:24].reshape(-1,3),rgb[:24,-24:].reshape(-1,3),rgb[-24:,:24].reshape(-1,3),rgb[-24:,-24:].reshape(-1,3)]),axis=0)
    r,g,b=np.moveaxis(rgb,-1,0)
    a=np.clip(1-(b-np.maximum(r,g))/max(bg[2]-max(bg[:2]),1),0,1)
    a=np.clip((a-.045)/.955,0,1)
    a*=np.clip((r-45)/55,0,1)*np.maximum(np.clip((r-b+12)/65,0,1),np.clip((np.minimum(r,g)-160)/65,0,1))
    a[a<.025]=0
    u=np.clip((rgb-(1-a[:,:,None])*bg)/np.maximum(a[:,:,None],.025),0,255)
    u[:,:,2]=np.minimum(u[:,:,2],u[:,:,1]*.94+7);u[a==0]=0
    rgba=np.concatenate([u,np.rint(a[:,:,None]*255)],axis=2).astype('uint8')
    arr=np.array(Image.fromarray(rgba).crop((255,-15,1025,755)).resize((W,W),Image.Resampling.LANCZOS))
    x=np.arange(W);edge=np.clip(np.minimum(x,x[::-1])/(18/320*W),0,1);edge=edge*edge*(3-2*edge)
    arr[:,:,3]=np.rint(arr[:,:,3]*edge[None,:]).astype(np.uint8);arr[arr[:,:,3]==0,:3]=0
    local=i%PER_PAGE
    if local==0: atlas=Image.new('RGBA',(COLS*STRIDE,ROWS*STRIDE))
    atlas.paste(Image.fromarray(arr),(local%COLS*STRIDE+2,local//COLS*STRIDE+2))
    if local==PER_PAGE-1:
        path=out/f'fire_tornado_{i//PER_PAGE}.webp'
        atlas.save(path,lossless=True,method=4)
        print(path.name,path.stat().st_size,flush=True)
    if i==50:
        # Icon derived from approved footage, not a new visual design.
        tile=Image.fromarray(arr); tile=tile.crop(tile.getchannel('A').getbbox());tile.thumbnail((236,236),Image.Resampling.LANCZOS)
        icon=Image.new('RGBA',(256,256));icon.paste(tile,((256-tile.width)//2,(256-tile.height)//2));icon.save(out/'fire_tornado_icon.webp',lossless=True)
assert not proc.stdout.read(1) and proc.wait()==0, 'Expected exactly 190 frames'
print('190 frames, 5 pages, RGBA8 budget MiB:',COLS*STRIDE*ROWS*STRIDE*5*4/1024**2)
