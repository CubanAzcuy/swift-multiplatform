#!/bin/zsh
# pixels.sh <adb serial> [feed|markdown]: compares the two apps' own windows. Needs Pillow. The header's icon turns, so it is left out.
A=(${ANDROID_HOME:-~/Library/Android/sdk}/platform-tools/adb -s $1); D=$(dirname "$0")/results/pixels-${2:-list}; mkdir -p $D; X=(${2:+-e screen $2})
for p in mini/.MiniBench kt/.KtBench; do n=${p%%/*}; rm -f $D/$n.png; f=/sdcard/Android/data/dev.swiftcompose.$n/files/shot.png
  $A shell am instrument -w -e shot 1 $X dev.swiftcompose.$p | grep -iE 'error|crash'; $A pull $f $D/$n.png >/dev/null && $A shell rm $f
done
[ -f $D/mini.png ] && [ -f $D/kt.png ] || { echo "NO PICTURE: an app did not start"; exit 1; }
python3 - $D <<'P'
import sys
from PIL import Image, ImageChops
a,b=[Image.open(sys.argv[1]+'/'+n+'.png').convert('RGB') for n in ('mini','kt')]
W,H=a.size; d=ImageChops.difference(a,b).crop((0,int(H*.15),W,H)); d.save(sys.argv[1]+'/diff.png')
n=sum(1 for p in d.getdata() if p!=(0,0,0)); print('different pixels:',n,'of',d.size[0]*d.size[1])
P
