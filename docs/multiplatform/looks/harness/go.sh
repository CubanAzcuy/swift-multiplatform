# go.sh <screen scale ...>: sync the sources, build and draw on kde-plasma, in the background there.
cd /private/tmp/claude-501/s/194602404226/scratchpad/par/look/SwiftMultiplatform
S="$HOME/Library/Application Support/SwiftVM/ssh_config"
rsync -a --exclude .build --exclude .git -e "ssh -F '$S' -o BatchMode=yes" ./ kde-plasma:work/look/lib/SwiftMultiplatform/
ssh -F "$S" -o BatchMode=yes kde-plasma "cd ~/work/look; rm -f run.log build.log; nohup setsid flock -o ~/turn.lock nice bash run.sh $* >run.log 2>&1 </dev/null &"
