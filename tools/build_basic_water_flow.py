"""Rebuild the confirmed A10 cold tidal burst atlas from the second Flow MP4.
Usage: python tools/build_basic_water_flow.py /path/to/source.mp4
Requires FFmpeg, Pillow, NumPy; offline only. No runtime video decoding.
"""
from pathlib import Path
import subprocess
import sys
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
W, H = 1280, 720
SIZE, PITCH, COLS, COUNT = 240, 244, 8, 32
# 0..2.583s from the 24fps source, every second frame.
raw = subprocess.check_output([
    'ffmpeg', '-v', 'error', '-i', sys.argv[1], '-an',
    '-vf', 'select=not(mod(n\\,2))', '-frames:v', str(COUNT),
    '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'])
frames = np.frombuffer(raw, np.uint8).reshape(-1, H, W, 3)
assert len(frames) == COUNT
atlas = Image.new('RGBA', (COLS * PITCH, 4 * PITCH))
yy, xx = np.indices((SIZE, SIZE))
rad = np.hypot(xx - (SIZE - 1) / 2, yy - (SIZE - 1) / 2) / (SIZE / 2.48)
rim = np.clip((1.22 - rad) / 0.16, 0, 1)
rim = rim * rim * (3 - 2 * rim)
for i, frame in enumerate(frames):
    rgb = frame.astype(np.float32)
    bg = np.median(np.concatenate([
        rgb[:24, :24].reshape(-1, 3), rgb[:24, -24:].reshape(-1, 3),
        rgb[-24:, :24].reshape(-1, 3), rgb[-24:, -24:].reshape(-1, 3)]), axis=0)
    r, g, b = rgb.transpose(2, 0, 1)
    # Magenta excess estimates foreground opacity. Remove residual screen spill
    # during unmixing; the approved source contains cool teal/white, not magenta.
    excess = np.minimum(r, b) - g
    a = 1 - excess / max(1, min(bg[0], bg[2]) - bg[1])
    a = np.clip((a - .06) / .94, 0, 1)
    a[a < .025] = 0
    unmix = np.clip((rgb - (1 - a[:, :, None]) * bg) / np.maximum(a[:, :, None], .025), 0, 255)
    unmix[:, :, 0] = np.minimum(unmix[:, :, 0], unmix[:, :, 1] * 1.04 + 5)
    unmix[:, :, 2] = np.minimum(unmix[:, :, 2], unmix[:, :, 1] * 1.32 + 10)
    # Resize in premultiplied color space, with fixed projection/anchor for
    # every frame, never dynamic bounding-box scaling. Map the source's
    # elliptical ground projection to the existing circular world footprint.
    rgba = np.dstack([unmix * a[:, :, None], a * 255]).round().astype(np.uint8)
    arr = np.asarray(Image.fromarray(rgba).crop((40, 0, 1240, 720)).resize((SIZE, SIZE), Image.Resampling.LANCZOS)).astype(np.float32)
    alpha = arr[:, :, 3] / 255
    arr[:, :, :3] = np.clip(arr[:, :, :3] / np.maximum(alpha[:, :, None], .004), 0, 255)
    # Lanczos ringing can reintroduce isolated colored pixels during unmixing.
    arr[:, :, 0] = np.minimum(arr[:, :, 0], arr[:, :, 1] * 1.04 + 5)
    arr[:, :, 2] = np.minimum(arr[:, :, 2], arr[:, :, 1] * 1.32 + 10)
    arr[:, :, 3] *= rim
    arr = arr.round().astype(np.uint8)
    arr[arr[:, :, 3] < 3] = 0
    atlas.paste(Image.fromarray(arr), (i % COLS * PITCH + 2, i // COLS * PITCH + 2))
path = ROOT / 'game/assets/sprites/water_basic_flow_frames.png'
atlas.save(path, optimize=True)
print(f'{COUNT} frames, {atlas.size}, {path.stat().st_size} bytes, RGBA8 {atlas.width*atlas.height*4/1024**2:.2f} MiB')
