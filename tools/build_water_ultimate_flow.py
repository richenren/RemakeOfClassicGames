"""Extract only the bounded C2 Flow advancing wave and its quiet final frost.
Usage: python tools/build_water_ultimate_flow.py source.mp4
Offline FFmpeg/Pillow/NumPy. No runtime video decode.
"""
from pathlib import Path
import subprocess
import sys
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / 'game/assets/sprites/ultimate'
W, H = 1280, 720
TW, TH = 320, 232
PX, PY = TW+4, TH+4
BOX = (190, 110, 1100, 610)
indices = np.rint(np.linspace(0, 28, 24)).astype(int)
raw = subprocess.check_output(['ffmpeg','-v','error','-i',sys.argv[1],'-an','-f','rawvideo','-pix_fmt','rgb24','-'])
frames = np.frombuffer(raw,np.uint8).reshape(-1,H,W,3)
assert len(frames)==190
def convert(n):
    rgb=frames[n].astype(np.float32)
    bg=np.median(np.concatenate([rgb[:24,:24].reshape(-1,3),rgb[:24,-24:].reshape(-1,3),rgb[-24:,:24].reshape(-1,3),rgb[-24:,-24:].reshape(-1,3)]),axis=0)
    r,g,b=rgb.transpose(2,0,1)
    a=np.clip((1-(np.minimum(r,b)-g)/max(1,min(bg[0],bg[2])-bg[1])-.06)/.94,0,1)
    color=np.clip((rgb-(1-a[:,:,None])*bg)/np.maximum(a[:,:,None],.025),0,255)
    color[:,:,0]=np.minimum(color[:,:,0],color[:,:,1]*1.04+5)
    color[:,:,2]=np.minimum(color[:,:,2],color[:,:,1]*1.42+12)
    pm=np.dstack([color*a[:,:,None],a*255]).round().astype(np.uint8)
    out=np.stack([np.asarray(Image.fromarray(pm[:,:,j]).crop(BOX).resize((TW,TH),Image.Resampling.LANCZOS)) for j in range(4)],axis=2).astype(np.float32)
    alpha=out[:,:,3]/255
    out[:,:,:3]=np.clip(out[:,:,:3]/np.maximum(alpha[:,:,None],.004),0,255)
    # Match cold cyan/steel-blue rather than the residual key-purple.
    out[:,:,1]=np.maximum(out[:,:,1],out[:,:,2]*0.83)
    out[:,:,0]=np.minimum(out[:,:,0],out[:,:,1]*0.93+4)
    out[:,:,2]=np.minimum(out[:,:,2],out[:,:,1]*1.25+7)
    out[:,:,3]*=np.clip((alpha-.05)/.24,0,1)
    arr=out.round().astype(np.uint8)
    arr[arr[:,:,3]<3]=0
    return Image.fromarray(arr)
atlas=Image.new('RGBA',(6*PX,4*PY))
for i,n in enumerate(indices):
    atlas.paste(convert(n),(i%6*PX+2,i//6*PY+2))
atlas.save(ROOT/'water_ultimate_flow.png',optimize=True)
convert(189).save(ROOT/'water_ultimate_residual.png',optimize=True)
print('Source indices:',indices.tolist(), 'atlas',atlas.size, 'bytes', (ROOT/'water_ultimate_flow.png').stat().st_size)
