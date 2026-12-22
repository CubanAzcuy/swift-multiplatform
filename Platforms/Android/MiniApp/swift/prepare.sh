#!/bin/sh
# Rebuilds swift/Sources: the library as committed in $BASE, minus left-out.txt, plus library.patch and new/.
set -e
cd "$(dirname "$0")"
BASE=4dbfa17
rm -rf Sources .base; mkdir .base
(cd "$(git rev-parse --show-toplevel)" && git archive $BASE MetalCompose/Sources) | tar -x -C .base
mv .base/MetalCompose/Sources Sources; rm -rf .base
while read -r f; do rm -r "$f"; done < left-out.txt
patch -s -p1 -d Sources < library.patch
cp -R new/Shim new/Mini Sources/; cp -R new/droid Sources/MetalCompose/droid
