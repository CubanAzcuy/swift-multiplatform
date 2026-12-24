S="$HOME/Library/Application Support/SwiftVM/ssh_config"
ssh -F "$S" -o BatchMode=yes kde-plasma 'cd ~/work/look; for i in $(seq 1 17); do grep -qE "DONE|FAILED" run.log && break; sleep 10; done; cat run.log | tail -8; tail -n 1 build.log | cut -c1-200; grep -E "error:" build.log | grep -v "SwiftCompile\|Build failed" | sed "s/\x1b\[[0-9;]*m//g" | sort -u | head -20 | cut -c1-300'
