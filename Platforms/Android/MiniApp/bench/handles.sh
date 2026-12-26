#!/bin/zsh
# handles.sh <serial> [steps]: the same touches on handles and menu in both apps, what differs in the text and in the pictures (needs Pillow).
A=(~/Library/Android/sdk/platform-tools/adb -s $1); D=$(cd "$(dirname "$0")" && pwd)/results/handles; mkdir -p $D
for p in kt/.KtHandles mini/.MiniHandles; do n=${p%%/*}; mkdir -p $D/$n; rm -f "${D:?}"/"${n:?}"/*.png(N)
  $A shell am instrument -w -e steps ${2:-10} dev.swiftcompose.$p | tr -d '\r' > $D/$n.txt
  # am instrument exits 0 whatever happens: two runs that failed alike would count as no difference.
  grep -q '^hold after the line' $D/$n.txt && ! grep -q 'Process crashed\|INSTRUMENTATION_FAILED' $D/$n.txt || { echo "$n did not finish"; cat $D/$n.txt; exit 1; }
  for f in $($A shell ls /sdcard/Android/data/dev.swiftcompose.$n/files/ | tr -d '\r' | grep handles-); do $A pull /sdcard/Android/data/dev.swiftcompose.$n/files/$f $D/$n/$f > /dev/null 2>&1; done
done
echo "$(wc -l < $D/kt.txt) lines in Compose, $(wc -l < $D/mini.txt) in Swift, $(diff $D/kt.txt $D/mini.txt | grep -c '^[<>]') different"
python3 - $D <<'P'
import sys,os
from PIL import Image,ImageChops
d=sys.argv[1]
for f in sorted(os.listdir(d+'/kt')):
    if not os.path.exists(d+'/mini/'+f): print(f,'missing'); continue
    a,b=[Image.open(d+'/'+n+'/'+f).convert('RGB') for n in('kt','mini')]
    a,b=[i.crop((0,60,i.width,i.height)) for i in(a,b)]; x=ImageChops.difference(a,b); n=sum(1 for p in x.getdata() if p!=(0,0,0)); print(f[8:-4],n,'pixels differ',x.getbbox() or '')
P
