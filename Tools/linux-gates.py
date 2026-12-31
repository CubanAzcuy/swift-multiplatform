#!/usr/bin/env python3
"""Lets Linux take the Android side of every `#if`. Run again after merging: it only changes lines it hasn't changed.
usage: python3 -I linux-gates.py <package folder>
A line ending in `// Android only` is left alone, and so are the files that are Android through and through."""
import pathlib, re, sys

root = pathlib.Path(sys.argv[1]) / 'Sources'
android_only = re.compile(r'(\.jni\.android\.swift|/JavaObject\.android\.swift|/AndroidView\.android\.swift)$')
# Modules whose Linux side is written apart from Android's.
apart = {'SwiftMultiplatformHttp', 'SwiftMultiplatformStorage', 'SwiftMultiplatformPlatformBridge', 'SwiftMultiplatformLocation', 'SwiftMultiplatformBluetooth', 'SwiftMultiplatformCapture', 'SwiftMultiplatformVideo'}
gate = re.compile(r'^\s*#(if|elseif)\b')
total = files = 0
for path in sorted(root.rglob('*.swift')):
    if android_only.search(path.as_posix()) or path.relative_to(root).parts[0] in apart:
        continue
    lines = path.read_text().split('\n')
    n = 0
    for i, line in enumerate(lines):
        if not gate.match(line) or 'os(Android)' not in line or 'os(Linux)' in line or line.rstrip().endswith('// Android only'):
            continue
        code, sep, comment = line.partition('//')
        code_new = code.replace('!os(Android)', '!(os(Android) || os(Linux))')
        if code_new == code:
            # `&&` binds tighter than `||`.
            code_new = code.replace('os(Android)', '(os(Android) || os(Linux))' if '&&' in code else 'os(Android) || os(Linux)')
        lines[i] = code_new + sep + comment
        n += 1
    if n:
        path.write_text('\n'.join(lines))
        total += n; files += 1
print(f'{total} lines in {files} files')
