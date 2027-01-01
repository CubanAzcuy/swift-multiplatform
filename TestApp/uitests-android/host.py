#!/usr/bin/env python3
# The computer's side of run.sh: installs the app, starts it, reads what it says, and starts it again after the test it
# died in or hung in. One start takes under two minutes; UITESTS_LOCK names a lock file to share the phone by.
#
# Golden pictures: the goldens are in the app (generate.py); what the tests write comes back into their __goldens__ folder, which
# UITESTS_TESTS or MacTestApp/UnitTests holds. MC_RECORD_GOLDENS=1 writes all of them anew.
import fcntl, glob, os, queue, re, shutil, subprocess, sys, tempfile, threading, time

APP = 'dev.swiftmultiplatform.uitests.android'
HERE = os.path.dirname(os.path.abspath(__file__))
APK = os.path.join(HERE, 'platform/android/app/build/outputs/apk/debug/app-debug.apk')
SECONDS, HANG = 75, 40
GOLDENS = os.path.join(os.environ.get('UITESTS_TESTS') or os.path.join(HERE, '../../MacTestApp/UnitTests'), '__goldens__')
RESULTS = f'/sdcard/Android/data/{APP}/files/golden-results'
RECORD = os.environ.get('MC_RECORD_GOLDENS') == '1'
# These take as long as they take: one measures, the other does 130 million conversions (49 s on a Pixel 3).
LONG, LONG_HANG = ('ObservationCostTests.', 'FontScaleConverterFactoryTest.testAllFeasibleScales'), 600

serial, dpi, wanted = sys.argv[1], sys.argv[2], sys.argv[3]
sdk = os.environ.get('ANDROID_HOME') or os.path.expanduser('~/Library/Android/sdk')
ADB = [os.path.join(sdk, 'platform-tools/adb'), '-s', serial]


def adb(*args, check=True):
    return subprocess.run(ADB + list(args), capture_output=True, text=True, check=check, timeout=180).stdout


def lines_of(process):
    q = queue.Queue()

    def read():
        for line in process.stdout:
            q.put(line.rstrip('\n'))
    threading.Thread(target=read, daemon=True).start()
    return q


class State:
    bundle = selected = 0
    after = ''
    done = False
    passed, skipped = [], []
    failed, crashed = [], []
    why = {}


def start(st):
    """One start of the app: until it is done, pauses, dies or hangs."""
    if 'isKeyguardShowing=true' in adb('shell', 'dumpsys', 'window'):
        sys.exit('The phone is locked. Unlock it and run again.')
    adb('shell', 'am', 'force-stop', APP)
    adb('logcat', '-c', check=False)
    log = subprocess.Popen(ADB + ['logcat', '-v', 'tag', 'MCTEST:V', 'Swift:V', 'SwiftRuntime:V', 'DEBUG:F', 'libc:F', 'AndroidRuntime:E', '*:S'],
                           stdout=subprocess.PIPE, text=True, errors='replace')
    q = lines_of(log)
    running, last, tail = None, time.time(), []
    adb('shell', f"am start -n {APP}/.TestActivity --es filter '{wanted}' --es after '{st.after}' --ei density {dpi} --ei seconds {SECONDS}"
        f" --ez record {'true' if RECORD else 'false'}")
    try:
        while True:
            try:
                line = q.get(timeout=1.5)
            except queue.Empty:
                alive = adb('shell', 'pidof', APP, check=False).strip()
                limit = LONG_HANG if running and running.startswith(LONG) else HANG
                hung = time.time() - last > limit
                if alive and not hung:
                    continue
                if not alive:
                    time.sleep(2)
                    while not q.empty():
                        tail = (tail + [q.get()])[-80:]
                if alive or q.empty():
                    died(st, running, 'no answer for %d s' % limit if alive else 'the app died', tail)
                    return
                continue
            tag, _, text = line.partition(': ')
            if not tag.rstrip().endswith('/MCTEST'):
                tail = (tail + [line])[-80:]
                continue
            last = time.time()
            text = text.replace('MCTEST ', '', 1)
            word, _, rest = text.partition(' ')
            name = rest.split(' ')[0]
            if word == 'PLAN':
                numbers = dict(p.split('=') for p in rest.split())
                st.bundle, st.selected = int(numbers['bundle']), int(numbers['selected'])
                print(text, flush=True)
            elif word == 'RUN':
                running, tail = name, []
            elif word == 'WHY':
                st.why.setdefault(name, []).append(rest[len(name) + 1:])
            elif word in ('PASS', 'FAIL', 'SKIP'):
                {'PASS': st.passed, 'FAIL': st.failed, 'SKIP': st.skipped}[word].append(name if word != 'SKIP' else rest)
                st.after, running = name, None
                print(text, flush=True)
                if word == 'FAIL':
                    for m in st.why.get(name, []):
                        print('    ' + m, flush=True)
            elif word == 'PAUSE':
                return
            elif word == 'DONE':
                st.done = True
                return
    finally:
        log.kill()
        adb('shell', 'am', 'force-stop', APP, check=False)


def where(tail):
    """The source lines of a crash's frames in the app's library, from the build's symbols."""
    library = os.path.join(HERE, '.build/symbols/arm64-v8a/libComposeApp.so')
    tool = glob.glob(os.path.join(sdk, 'ndk/*/toolchains/llvm/prebuilt/*/bin/llvm-symbolizer'))
    frames = [m.group(1) for line in tail for m in [re.search(r'#\d+ pc ([0-9a-f]+) .*libUiTests\.so', line)] if m]
    if not frames or not tool or not os.path.exists(library):
        return []
    out = subprocess.run([sorted(tool)[-1], '--obj=' + library, '--demangle', '--inlines'] + ['0x' + f for f in frames[:8]],
                         capture_output=True, text=True).stdout.split('\n')
    pairs = [(out[i], out[i + 1]) for i in range(len(out) - 1) if out[i] and out[i + 1].startswith('/')]
    return [f'at {f[:120]} ({p.split("/Sources/")[-1]})' for f, p in pairs if '<compiler-generated>' not in p][:6]


def died(st, running, how, tail):
    if not running:
        print('The app stopped outside a test: ' + how)
        for line in tail[-15:]:
            print('    ' + line)
        bring_goldens()
        sys.exit(1)
    printed = adb('shell', 'cat', f'/sdcard/Android/data/{APP}/files/output.txt', check=False).splitlines()
    said = [l for l in printed if 'Fatal error' in l or 'error:' in l][-3:]
    said += [l for l in tail if 'Fatal error' in l or 'error:' in l or 'Abort message' in l or 'signal ' in l or 'FATAL' in l]
    said = where(tail) + said
    st.crashed.append(running)
    st.why[running] = [how] + said[:8]
    st.after = running
    print(f'CRASH {running} {how}', flush=True)
    for line in said[:8]:
        print('    ' + line[:400], flush=True)


def locked(work):
    path = os.environ.get('UITESTS_LOCK')
    if not path:
        return work()
    with open(path, 'a') as f:
        fcntl.flock(f, fcntl.LOCK_EX)       # as `lockf -k` takes it
        try:
            return work()
        finally:
            fcntl.flock(f, fcntl.LOCK_UN)


def unheard(st):
    """Selected tests nothing was heard of: the system's log drops lines when many short tests end at once."""
    listed = re.findall(r'^    \w+\("(\w+)", "(\w+)"', open(os.path.join(HERE, 'runner/Generated.swift')).read(), re.M)
    names = wanted.split(',') if wanted else []
    heard = set(st.passed + st.failed + st.crashed + [s.split(' ')[0] for s in st.skipped])
    return [f'{c}.{t}' for c, t in listed if (not names or c in names or f'{c}.{t}' in names) and f'{c}.{t}' not in heard]


def bring_goldens():
    """What the tests wrote: new goldens, and for those that differ the picture and where."""
    with tempfile.TemporaryDirectory() as folder:
        adb('pull', RESULTS + '/.', folder, check=False)
        written = sorted(glob.glob(os.path.join(folder, '*.png')))
        if not written:
            return
        os.makedirs(GOLDENS, exist_ok=True)
        for picture in written:
            shutil.copy(picture, GOLDENS)
            print(f'Wrote {os.path.abspath(os.path.join(GOLDENS, os.path.basename(picture)))}')


st = State()
# What an earlier run left, here and on the phone.
for old in glob.glob(os.path.join(glob.escape(GOLDENS), '*.android.actual.png')) + glob.glob(os.path.join(glob.escape(GOLDENS), '*.android.diff.png')):
    os.remove(old)
adb('shell', 'rm', '-rf', RESULTS, check=False)


def install_and_start():
    # Under one lock: others install their own build of the same app.
    adb('install', '-r', APK)
    start(st)


for _ in range(200):
    locked(install_and_start)
    if st.done:
        break
    time.sleep(1)
missing = unheard(st)
if st.done and missing:
    print(f'Nothing heard of {len(missing)} tests, so they run again: ' + ' '.join(missing), flush=True)
    selected = st.selected
    # A few at a time: the list goes over a command line, and few lines are not dropped.
    for i in range(0, len(missing), 20):
        wanted, st.after, st.done = ','.join(missing[i:i + 20]), '', False
        for _ in range(20):
            locked(install_and_start)
            if st.done:
                break
    st.selected = selected
bring_goldens()
ran = len(st.passed) + len(st.failed) + len(st.crashed)
print(f'\n{st.bundle} tests in the bundle, {st.selected} selected, {ran} ran: {len(st.passed)} passed, {len(st.failed)} failed, '
      f'{len(st.crashed)} crashed; {len(st.skipped)} skipped')
for n in st.failed:
    print('FAILED  ' + n)
for n in st.crashed:
    print('CRASHED ' + n)
with open(os.path.join(HERE, '.build/results.txt'), 'w') as out:
    for kind, names in (('PASS', st.passed), ('FAIL', st.failed), ('CRASH', st.crashed), ('SKIP', st.skipped)):
        for n in names:
            out.write(f'{kind}\t{n}\n')
            for m in st.why.get(n.split(' ')[0], []):
                out.write(f'WHY\t{n.split(" ")[0]}\t{m}\n')
short = ran + len(st.skipped) < st.selected or st.selected == 0
if short:
    print(f'Fewer tests ran than selected: {ran + len(st.skipped)} of {st.selected}.')
sys.exit(1 if st.failed or st.crashed or short else 0)
