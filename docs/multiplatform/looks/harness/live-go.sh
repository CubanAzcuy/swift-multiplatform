S="$HOME/Library/Application Support/SwiftVM/ssh_config"
ssh -F "$S" -o BatchMode=yes kde-plasma "cd work/look; rm -f live/*.ppm; flock -o -w 300 ~/turn.lock timeout 220 bash live.sh $* 2>&1 | tail -3"
rsync -a -e "ssh -F '$S' -o BatchMode=yes" "kde-plasma:work/look/live/*.ppm" /private/tmp/claude-501/s/194602404226/scratchpad/look-live/
cd /private/tmp/claude-501/s/194602404226/scratchpad/look-live && python3 -c "
import glob
from PIL import Image
for f in glob.glob('*.ppm'): Image.open(f).save(f[:-3]+'png')"
