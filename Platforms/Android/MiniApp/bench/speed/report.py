#!/usr/bin/env python3
"""report.py OUT: medians of what ipad.sh and phone.sh left in OUT/raw, as Markdown tables with the spread."""
import collections, glob, os, re, statistics, sys
import xml.etree.ElementTree as ET

OUT = sys.argv[1]
bad = []


def rows(path):
    root = ET.parse(path).getroot()
    ids = {e.attrib['id']: e for e in root.iter() if 'id' in e.attrib}
    cols = [c.findtext('mnemonic') for c in root.iter('col')]
    for r in root.iter('row'):
        yield dict(zip(cols, [ids.get(e.attrib['ref'], e) if 'ref' in e.attrib else e for e in r]))


def name_of(element):
    return re.sub(r' \(\d+\)$', '', element.attrib.get('fmt', '?'))


def union(spans):
    total, end = 0, -1
    for a, b in sorted(spans):
        if b > end:
            total += b - max(a, end)
            end = b
    return total


def activity(path, process):
    """Memory of the app in MB, and the compositor's processor ms a frame."""
    seen, memory = collections.defaultdict(list), None
    for c in rows(path):
        try:
            t, cpu = int(c['start'].text), int(c['cpu-total'].text)
        except Exception:
            continue
        name = name_of(c['process'])
        seen[(name, c['process'].attrib.get('fmt'))].append((t, cpu))
        if name == process:
            try:
                memory = int(c['memory-physical-footprint'].text) / 1e6
            except Exception:
                pass
    board = 0
    for (name, _), v in seen.items():
        v = sorted(x for x in v if x[0] >= 1e9)  # the first second is Instruments attaching
        if name == 'backboardd' and len(v) > 1:
            board += (v[-1][1] - v[0][1]) / 1e6 / ((v[-1][0] - v[0][0]) / 1e9) / 60
    return memory, board


def graphics(path, process):
    """Time on the graphics chip a frame: the app's, and the compositor's."""
    spans, lo, hi = collections.defaultdict(list), None, None
    for c in rows(path):
        try:
            a, d = int(c['start'].text), int(c['duration'].text)
        except Exception:
            continue
        lo, hi = a if lo is None else min(lo, a), a + d if hi is None else max(hi, a + d)
        if 'process' in c:
            spans[name_of(c['process'])].append((a, a + d))
    if lo is None:
        return None, None
    seconds = (hi - lo) / 1e9
    return tuple(union(spans.get(p, [])) / 1e6 / seconds / 60 for p in (process, 'backboardd'))


def speeds(path):
    st = collections.Counter()
    for c in rows(path):
        try:
            d = int(c['duration'].text)
        except Exception:
            continue
        for k, v in c.items():
            value = v.attrib.get('fmt', v.text) or ''
            if k not in ('start', 'duration') and re.fullmatch('Minimum|Medium|Maximum', value):
                st[value] += d
    return st.most_common(1)[0][0] if st else '?'


def cell(values, digits=1):
    v = [x for x in values if x is not None]
    if not v:
        return 'not measured'
    middle = f'{statistics.median(v):.{digits}f}'
    if len(v) > 1 and f'{min(v):.{digits}f}' != f'{max(v):.{digits}f}':
        middle += f' ({min(v):.{digits}f}–{max(v):.{digits}f})'
    return middle


def read(path):
    return open(path, errors='replace').read() if os.path.exists(path) else ''


def found(pattern, text):
    m = re.search(pattern, text, re.M)
    return m.group(1) if m else '?'


def versions():
    """Of what was built and measured: build.sh's versions.txt and the device files of the two runs."""
    v = read(f'{OUT}/versions.txt')
    here = os.path.dirname(os.path.abspath(__file__))
    ipados = found(r'^ipados: (\S+)', read(f'{OUT}/raw/ipad/device.txt'))
    android = found(r'Android (\S+)', read(f'{OUT}/raw/phone/device.txt'))
    commit = found(r'^commit: (\w+)', v)
    multiplatform = found(r'org\.jetbrains\.compose"\) version "([\d.]+)', v)
    google = found(r'compose\.foundation:foundation:([\d.]+)', v)
    flutter = found(r'^Flutter ([\d.]+)', v)
    dart = found(r'Dart ([\d.]+)', v + read(f'{OUT}/dart.txt'))
    kotlin = found(r'multiplatform"\) version "([\d.]+)', read(f'{here}/../../ios-app/build.gradle.kts'))
    xcode = found(r'^Xcode ([\d.]+)', v)
    google_kotlin = found(r'plugin\.compose"\) version "([\d.]+)', read(f'{here}/../../kotlin-app/build.gradle.kts'))
    return {'ipad': {'ours': f'{commit}, Xcode {xcode}, iPadOS {ipados}', 'swiftui': f'iPadOS {ipados}, Xcode {xcode}',
                     'flutter': f'Flutter {flutter}, Dart {dart}', 'compose': f'{multiplatform}, Kotlin {kotlin}'},
            'phone': {'mini': f'{commit}, Android {android}', 'kt': f'Compose {google}, Kotlin {google_kotlin}, Android {android}'}}


def stacks(title, names, keys, got, columns):
    """One row a stack: its name, version, then the numbers."""
    print(f'\n### {title}\n')
    print('| Stack | Version | ' + ' | '.join(c[0] for c in columns) + ' |')
    print('|---' * (len(columns) + 2) + '|')
    for app, name in names.items():
        print(f'| {name} | {keys[app]} | ' + ' | '.join(cell(got[app][k], d) for _, k, d in columns) + ' |')


def ipad():
    names = {'ours': ('Ours', 'SwiftMultiplatformLab'), 'swiftui': ('SwiftUI', 'MiniSwiftUI'),
             'flutter': ('Flutter', 'Runner'), 'compose': ('Compose Multiplatform', 'MiniCompose')}
    documents = set()
    for page in ('dashboard', 'dashboardFull', 'dashboardStill', 'document'):
        got = {app: collections.defaultdict(list) for app in names}
        clocks = collections.defaultdict(collections.Counter)
        for app, (_, process) in names.items():
            for txt in sorted(glob.glob(f'{OUT}/raw/ipad/{page}-{app}-*.txt')):
                base = txt[:-4]
                text = open(txt, errors='replace').read()
                line = re.search(r'^measured frames=(\d+) cpums=([\d.]+) percent=\d+ mcycles=([\d.]+) minstructions=([\d.]+)', text, re.M)
                doc = re.search(r'^document blocks=\d+ characters=\d+', text, re.M)
                if not line or (page == 'document') != bool(doc):
                    bad.append(os.path.basename(base) + ': no measured line, or the wrong page')
                    continue
                if doc:
                    documents.add(doc.group(0))
                g = got[app]
                for key, value in zip(('frames', 'ms', 'cycles', 'instructions'), map(float, line.groups())):
                    g[key].append(value)
                try:
                    memory, board = activity(base + '.am.xml', process)
                    g['memory'].append(memory)
                    g['board'].append(board)
                    g['total'].append(g['ms'][-1] + board)
                except Exception as e:
                    bad.append(f'{os.path.basename(base)}: Activity Monitor: {e}')
                try:
                    mine, theirs = graphics(base + '.gpu.xml', process)
                    g['gpu'].append(mine)
                    g['gpuboard'].append(theirs)
                    if mine is not None:
                        g['graphics'].append(mine + theirs)
                    clocks[app][speeds(base + '.states.xml')] += 1
                except Exception as e:
                    bad.append(f'{os.path.basename(base)}: Metal trace: {e}')
        columns = [('Memory, MB', 'memory', 0)]
        if page == 'dashboardStill':  # nothing moves: what it still costs to stand there
            columns = [('Processor ms a frame, app', 'ms', 2)] + columns
        else:
            columns = [('Processor work (million cycles a frame)', 'cycles', 1), ('Graphics time app+system (ms a frame)', 'graphics', 1),
                       ('Million instructions a frame', 'instructions', 1), ('Processor ms a frame, app', 'ms', 1),
                       ('Processor ms a frame, system compositor', 'board', 1),
                       ('Processor ms a frame, app+compositor', 'total', 1), ('Graphics ms, app alone', 'gpu', 1),
                       ('Frames in 10 s', 'frames', 0)] + columns
        stacks(f'iPad Air 4: {page}', {k: n[0] for k, n in names.items()}, versions()['ipad'], got, columns)
        if page != 'dashboardStill':
            print('\nGraphics chip speed in most of each recording: ' + '; '.join(
                f'{names[a][0]} ' + ', '.join(f'{k} {v}×' for k, v in clocks[a].items()) for a in names))
    print('\nDocument as each app read it:', sorted(documents))


STILL = ('dashboardStill', 'controls', 'fields', 'opening')  # nothing moves: memory only


def phone():
    screens = ('list', 'list-scroll', 'feed', 'feed-scroll', 'markdown', 'markdown-scroll', 'dashboard', 'dashboardFull', 'dashboardStill', 'tv', 'controls', 'fields', 'opening')
    for s in screens:
        got = {app: collections.defaultdict(list) for app in ('mini', 'kt')}
        for app in got:
            for txt in sorted(glob.glob(f'{OUT}/raw/phone/{s}-{app}-*.txt')):
                text = open(txt, errors='replace').read()
                g = got[app]
                frames = re.search(r'Total frames rendered: (\d+)', text)
                frames = int(frames.group(1)) if frames else 0
                memory = re.search(r'^\s*TOTAL(?: PSS:)?\s+(\d+)', text, re.M)
                if memory:
                    g['memory'].append(int(memory.group(1)) / 1024)
                if s in STILL:
                    continue
                values = {}
                for key, event, unit in (('cycles', 'cpu-cycles', 1e6), ('instructions', 'instructions', 1e6), ('ms', 'task-clock', 1)):
                    m = re.search(r'([\d,.]+)(?:\(ms\))?\s+' + event, text)
                    if m and frames:
                        values[key] = float(m.group(1).replace(',', '')) / unit / frames
                if len(values) != 3:
                    bad.append(os.path.basename(txt) + ': incomplete')
                    continue
                for key, value in values.items():
                    g[key].append(value)
                g['frames'].append(frames)
                for key, pattern in (('late', r'Janky frames: \d+ \(([\d.]+)%'), ('gpu', r'50th gpu percentile: (\d+)ms')):
                    m = re.search(pattern, text)
                    if m:
                        g[key].append(float(m.group(1)))
        columns = [('Memory, MB (PSS)', 'memory', 0)]
        if s not in STILL:
            columns = [('Processor work (million cycles a frame)', 'cycles', 1), ('Graphics time, median frame (gfxinfo, whole ms)', 'gpu', 0),
                       ('Million instructions a frame', 'instructions', 1), ('Processor ms a frame', 'ms', 1),
                       ('Late frames, %', 'late', 1), ('Frames in 5 s', 'frames', 0)] + columns
        if s.endswith('-scroll'):
            columns = [c for c in columns if c[1] != 'memory']  # meminfo often says nothing while the swipes go on
        stacks(f'Pixel 3: {s}', {'mini': 'Ours', 'kt': "Google's Compose"}, versions()['phone'], got, columns)


ipad()
phone()
print('\nRuns left out:', bad or 'none')
