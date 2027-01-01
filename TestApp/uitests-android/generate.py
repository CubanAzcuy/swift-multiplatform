#!/usr/bin/env python3
# Lists the tests of the files in tests.txt: links the files into runner/tests and writes runner/Generated.swift (a folder called swift would stop swiftly). XCTest on
# Android has no discovery. A test inside an `#if` that is false on Android is listed as skipped.
import glob, os, re, shutil, sys

# With UITESTS_PACKAGES="http storage" it lists the tests of those packages instead, from their folders in SWIFT_MULTIPLATFORM_LOCAL.
# `generate.py linux` lists them for the program that runs on Linux (run-linux.sh).
# With UITESTS_TESTS=folder it lists the tests of that folder: an app's, for `swift-multiplatform android test`, which also names the
# app's assets in UITESTS_ASSETS. The goldens in the tests' __goldens__ folder go into the test app's assets.
SYSTEM = 'Linux' if sys.argv[1:] == ['linux'] else 'Android'
here = os.path.dirname(os.path.abspath(__file__))
unit = os.path.join(here, '../../MacTestApp/UnitTests')


def paths():
    """The files with the tests, and the helpers that belong to them."""
    if folder := os.environ.get('UITESTS_TESTS'):
        return sorted(glob.glob(os.path.join(glob.escape(folder), '**/*.swift'), recursive=True)) or sys.exit(f'no tests in {folder}')
    if packages := os.environ.get('UITESTS_PACKAGES', '').split():
        local = os.environ.get('SWIFT_MULTIPLATFORM_LOCAL') or sys.exit('UITESTS_PACKAGES needs SWIFT_MULTIPLATFORM_LOCAL')
        out = [f for p in packages for f in sorted(glob.glob(f'{local}/swift-multiplatform-{p}/Tests/**/*.swift', recursive=True))]
        return out or sys.exit(f'no tests in {packages}')
    out = []
    for line in open(os.path.join(here, 'tests.txt')):
        line = line.split('#')[0].strip()
        if line:
            out.append(os.path.join(unit, line + '.swift'))
    return out


def code_only(text):
    """The text without comments and the insides of strings, line numbers kept, so braces can be counted."""
    out, i, n = [], 0, len(text)
    token = re.compile(r'//[^\n]*|/\*|#*"""|#*"', re.S)
    while i < n:
        m = token.search(text, i)
        if not m:
            out.append(text[i:]); break
        out.append(text[i:m.start()])
        t = m.group(0)
        if t.startswith('//'):
            i = m.end()
        elif t == '/*':
            depth, j = 1, m.end()
            while depth and j < n:
                if text.startswith('/*', j): depth += 1; j += 2
                elif text.startswith('*/', j): depth -= 1; j += 2
                else: j += 1
            out.append('\n' * text.count('\n', m.start(), j)); i = j
        else:
            i = skip_string(text, m.end(), t)
            out.append('""' + '\n' * text.count('\n', m.start(), i))
    return ''.join(out)


def skip_string(text, j, opening):
    hashes = opening.count('#')
    close = opening.lstrip('#') + '#' * hashes
    escape = '\\' + '#' * hashes
    while j < len(text):
        if text.startswith(close, j):
            return j + len(close)
        if text.startswith(escape, j):
            k = j + len(escape)
            if text.startswith('(', k):       # an interpolation, which may hold strings
                depth, k = 1, k + 1
                while depth and k < len(text):
                    q = re.match(r'#*"""|#*"', text[k:])
                    if q: k = skip_string(text, k + len(q.group(0)), q.group(0)); continue
                    depth += {'(': 1, ')': -1}.get(text[k], 0); k += 1
                j = k
            else:
                j = k + 1
            continue
        j += 1
    return j


def holds(condition):
    """Whether an `#if` condition is true in this build."""
    c = re.sub(r'canImport\((\w+)\)', lambda m: str(m.group(1) not in ('Darwin', 'UIKit', 'AppKit', 'SwiftUI', 'Metal', 'QuartzCore', 'CoreGraphics', 'CoreText', 'ImageIO')), condition)
    c = re.sub(r'os\((\w+)\)', lambda m: str(m.group(1) == SYSTEM), c)
    c = re.sub(r'targetEnvironment\(\w+\)', 'False', c)
    c = c.replace('&&', ' and ').replace('||', ' or ').replace('!', ' not ').replace('DEBUG', 'True')
    return bool(eval(c, {'__builtins__': {}}, {}))


def tests(path):
    """(class, name, is async, why skipped) of each test in the file, in order."""
    stack, depth, scopes, found, pending = [], 0, [], [], None      # stack: (active, any branch taken) of each #if
    for line in code_only(open(path).read()).split('\n'):
        s = line.strip()
        if s.startswith('#if '):
            v = holds(s[4:]); stack.append([v, v, s[4:].strip(), depth, None]); continue
        if s.startswith('#elseif '):
            top = stack[-1]; v = not top[1] and holds(s[8:]); top[0] = v; top[1] = top[1] or v; depth = top[3]; continue
        if s == '#else':
            top = stack[-1]; top[0] = not top[1]; depth = top[3]; continue
        if s == '#endif':
            stack.pop(); continue
        off = next((f for f in stack if not f[0]), None)
        at = 0
        events = [(m.start(), 'class', m.group(2), m.group(3)) for m in re.finditer(r'\b(class|extension)\s+(\w+)\s*(?::\s*([\w.]+))?', line)
                  if not line[m.end(1):].lstrip().startswith('func ')]
        events += [(m.start(), 'func', m.group(1), m.group(2)) for m in re.finditer(r'\bfunc\s+(test\w*)\s*\(\s*\)\s*(async)?', line)
                   if not re.search(r'\b(private|fileprivate|static)\b', line[:m.start()])]
        events += [(i, c, None, None) for i, c in enumerate(line) if c in '{}']
        for _, kind, a, b in sorted(events, key=lambda e: e[0]):
            if kind == 'class':
                pending = (a, b)
            elif kind == '{':
                depth += 1
                if pending:
                    scopes.append((pending[0], depth, pending[1])); pending = None
            elif kind == '}':
                if scopes and scopes[-1][1] == depth: scopes.pop()
                depth -= 1
            elif kind == 'func' and scopes and depth == scopes[-1][1]:
                found.append((scopes[-1][0], a, bool(b), None if not off else f'not on {SYSTEM}: #if ' + off[2]))
        if off:
            continue
    return found


def shared(path):
    """The names other files may take from this one: what it declares outside every type or in an extension, unless private."""
    names, depth, extension = set(), 0, False
    for line in code_only(open(path).read()).split('\n'):
        s = line.strip()
        if depth == 0:
            extension = re.match(r'(?!.*\b(?:file)?private\b).*\bextension\b', s) is not None
        m = re.match(r'(?!.*\b(?:file)?private\b[^{=]*\b(?:func|class|struct|enum|let|var|typealias|protocol|actor)\b)'
                     r'(?:.*?\s)?(?:func|class|struct|enum|let|var|typealias|protocol|actor)\s+(\w+)', s)
        if m and (depth == 0 or depth == 1 and extension):
            names.add(m.group(1))
        depth += line.count('{') - line.count('}')
    return names


def part(files, number, count):
    """The files of one part of `count`, and with them those they take something from (whose tests belong to another part)."""
    own = files[number - 1::count]
    declared = {f: shared(f) for f in files}
    words = {f: set(re.findall(r'\w+', code_only(open(f).read()))) for f in files}
    out = list(own)
    for f in out:       # grows while it is walked
        out += [o for o in files if o not in out and declared[o] & words[f]]
    return own, [f for f in files if f in out]


def goldens():
    """The folder with the pictures the tests compare with (GoldenSnapshot.android.swift)."""
    return os.path.join(os.environ.get('UITESTS_TESTS') or unit, '__goldens__')


def test_classes(files):
    """The classes that are test cases: those of XCTestCase, of a class named ...TestCase, or of one of these."""
    parents = {}
    for path in files:
        parents.update(re.findall(r'class\s+(\w+)(?:<[^>{]*>)?\s*:\s*([\w.]+)', code_only(open(path).read())))
    found = {c for c, p in parents.items() if p.endswith('TestCase')}
    while more := {c for c, p in parents.items() if p in found} - found:
        found |= more
    return found


def copy_assets():
    """The app's assets, and the Android goldens in the folder goldens."""
    assets = os.path.join(here, 'platform/android/app/src/main/assets')
    shutil.rmtree(assets, ignore_errors=True)
    if folder := os.environ.get('UITESTS_ASSETS'):
        if os.path.isdir(folder):
            shutil.copytree(folder, assets)
    os.makedirs(os.path.join(assets, 'goldens'), exist_ok=True)
    for picture in glob.glob(os.path.join(glob.escape(goldens()), '*.android.png')):
        shutil.copy(picture, os.path.join(assets, 'goldens'))
    return assets


def main():
    files = paths()
    own = files
    # UITESTS_PART=2/4: the second of four parts, for a computer without the memory to compile them all as one module.
    if p := os.environ.get('UITESTS_PART'):
        number, count = map(int, p.split('/'))
        own, files = part(files, number, count)
    linked = os.path.join(here, 'runner/tests')
    os.makedirs(linked, exist_ok=True)
    # The activity's class: with the platform package it is one that the package's Kotlin half can be installed in.
    bridge = 'platform' in os.environ.get('UITESTS_PACKAGES', '').split()
    with open(os.path.join(here, 'platform/android/app/src/main/java/dev/swiftmultiplatform/uitests/android/TestBase.java'), 'w') as f:
        f.write('// Written by generate.py.\npackage dev.swiftmultiplatform.uitests.android;\n\n' + (
            'abstract class TestBase extends androidx.activity.ComponentActivity {\n'
            '    void attachPlatform() { dev.swiftmultiplatform.platform.PlatformBridge.INSTANCE.install(this); }\n}\n' if bridge else
            'abstract class TestBase extends android.app.Activity {\n    void attachPlatform() {}\n}\n'))
    # Package.swift reads UITESTS_PACKAGES, which the kept list of packages doesn't know.
    kept = os.path.join(here, '.build/packages-android.txt')
    if os.path.exists(kept):
        os.remove(kept)
    # The media files of a package's tests: the app's assets.
    assets = copy_assets()
    for path in files:
        folder = os.path.join(os.path.dirname(path), 'Media')
        if os.environ.get('UITESTS_PACKAGES') and os.path.isdir(folder):
            shutil.copytree(folder, os.path.join(assets, 'Media'), dirs_exist_ok=True)
    for f in os.listdir(linked):
        os.remove(os.path.join(linked, f))
    lines, total = [], 0
    cases = test_classes(files)
    for path in files:
        name = os.path.splitext(os.path.basename(path))[0]
        os.symlink(os.path.relpath(path, linked), os.path.join(linked, name + '.swift'))
        for cls, func, is_async, why in tests(path) if path in own else []:
            if cls not in cases:
                sys.exit(f'{name}: {cls}.{func} is in a class this script does not know as a test case')
            total += 1
            if why:
                lines.append(f'    skipped("{cls}", "{func}", "{why}"),')
            elif is_async:
                lines.append(f'    asyncTest("{cls}", "{func}") {{ (t: {cls}) in try await t.{func}() }},')
            else:
                lines.append(f'    test("{cls}", "{func}") {{ (t: {cls}) in try t.{func}() }},')
    with open(os.path.join(here, 'runner/Generated.swift'), 'w') as out:
        out.write('// Written by generate.py.\nimport XCTest\n\nlet allUiTests: [UiTest] = [\n' + '\n'.join(lines) + '\n]\n')
    print(f'{total} tests in {len(own)} files' + (f', and {len(files) - len(own)} files they need' if len(files) > len(own) else ''))


main()
