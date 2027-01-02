#!/bin/zsh
# shots.sh OUT UDID: one screenshot of every page of every iPad app that ipad.sh installed, into OUT/raw/shots.
[ -n "$2" ] || { echo "shots.sh OUT UDID"; exit 1; }
OUT=$(cd $1 && pwd); D=$2; H=${0:A:h}; W=$OUT/raw/shots; rm -rf $W $OUT/shots.xcresult $OUT/shots-project; mkdir -p $W $OUT/shots-project; cp $H/shots/* $OUT/shots-project/
xcodegen generate --quiet --spec $OUT/shots-project/project.yml --project $OUT/shots-project || exit 1
xcodebuild test -project $OUT/shots-project/Shots.xcodeproj -scheme Shots -destination id=$D -derivedDataPath $OUT/dd-shots -resultBundlePath $OUT/shots.xcresult -allowProvisioningUpdates > $OUT/shots.log 2>&1 || { grep -E 'error:|failed' $OUT/shots.log | head -10 | cut -c1-250; exit 1; }
xcrun xcresulttool export attachments --path $OUT/shots.xcresult --output-path $W/all > /dev/null || exit 1
python3 -I - $W <<'P'
import json, os, re, shutil, sys
w = sys.argv[1]
for test in json.load(open(f'{w}/all/manifest.json')):
    for a in test['attachments']:
        m = re.match(r'((?:dashboard|dashboardFull|dashboardStill|document)-[a-z]+)', a['suggestedHumanReadableName'])
        if m:
            shutil.copy(f"{w}/all/{a['exportedFileName']}", f'{w}/{m.group(1)}.png')
P
rm -rf $W/all; echo "$(ls $W | wc -l | tr -d ' ') screenshots"; echo SHOTS-END
