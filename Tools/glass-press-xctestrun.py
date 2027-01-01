# Makes Xcode keep a screen recording of every UI test, passed or not: glass-press-xctestrun.py IN.xctestrun OUT.xctestrun
import plistlib, sys

with open(sys.argv[1], "rb") as f:
    run = plistlib.load(f)
# Format 2 lists the targets under configurations, format 1 at the top.
targets = [t for c in run.get("TestConfigurations", []) for t in c["TestTargets"]]
targets += [v for k, v in run.items() if k != "__xctestrun_metadata__" and isinstance(v, dict) and "TestBundlePath" in v]
for target in targets:
    target["PreferredScreenCaptureFormat"] = "screenRecording"
    target["SystemAttachmentLifetime"] = "keepAlways"
with open(sys.argv[2], "wb") as f:
    plistlib.dump(run, f)
