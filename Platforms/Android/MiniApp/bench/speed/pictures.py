#!/usr/bin/env python3
"""pictures.py OUT DEST: the screenshots of phone.sh and shots.sh, without the status bar, 600 px wide, as JPEG. Needs Pillow."""
import glob, os, sys
from PIL import Image

out, dest = sys.argv[1], sys.argv[2]
os.makedirs(dest, exist_ok=True)
found = [(p, 'phone', 66) for p in glob.glob(f'{out}/raw/phone/*-1.png')] + [(p, 'ipad', 48) for p in glob.glob(f'{out}/raw/shots/*.png')]
for path, device, bar in found:
    name = os.path.basename(path)[:-4].removesuffix('-1').replace('-mini', '-ours').replace('-kt', '-google')
    picture = Image.open(path).convert('RGB')
    picture = picture.crop((0, bar, picture.width, picture.height))
    picture = picture.resize((600, round(picture.height * 600 / picture.width)), Image.LANCZOS)
    picture.save(f'{dest}/{device}-{name}.jpg', quality=82, optimize=True)
print(len(found), 'pictures')
