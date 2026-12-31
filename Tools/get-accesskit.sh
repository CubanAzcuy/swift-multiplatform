#!/bin/sh
# AccessKit's C API (accesskit-c, MIT or Apache 2.0) for the Linux window's screen reader support: its official release, as a
# static library with a pkg-config file. The release has x86 and x86_64; elsewhere it is built from its source, with cargo.
# usage: get-accesskit.sh [folder]      default ~/dl/accesskit
set -eu
version=0.24.0
zip=accesskit-c-$version.zip
sha=648da01c966ad94aef91d15b3af3ffb1f988c137368608b441e3ca4e949cc186
to=${1:-$HOME/dl/accesskit}
case $(uname -m) in x86_64) arch=x86_64 ;; i?86) arch=x86 ;; *) arch= ;; esac
command -v unzip >/dev/null || { echo "unzip is missing." >&2; exit 1; }
[ -n "$arch" ] || command -v cargo >/dev/null || { echo "cargo is missing: there is no AccessKit release for $(uname -m), so it is built here." >&2; exit 1; }
mkdir -p "$to"
[ -f "$to/$zip" ] || curl -fL --retry 3 -o "$to/$zip" "https://github.com/AccessKit/accesskit-c/releases/download/$version/$zip"
echo "$sha  $to/$zip" | sha256sum -c -
# A folder of its own for unpacking, and one for the version: nothing else in $to is touched.
work=$(mktemp -d "$to/build.XXXXXX")
out="$to/$version"
mkdir -p "$out/include" "$out/lib/pkgconfig"
unzip -q "$to/$zip" -d "$work"
source="$work/accesskit-c-$version"
cp "$source/include/accesskit.h" "$out/include/"
cp "$source"/LICENSE* "$out/"
if [ -n "$arch" ]; then
  cp "$source/lib/linux/$arch/static/libaccesskit.a" "$out/lib/"
else
  (cd "$source" && cargo build --release --locked)
  cp "$source/target/release/libaccesskit.a" "$out/lib/"
fi
cat >"$out/lib/pkgconfig/accesskit.pc" <<END
Name: accesskit
Description: AccessKit's C API
Version: $version
Cflags: -I$to/current/include
Libs: -L$to/current/lib -laccesskit -lm -ldl -lpthread
END
ln -sfn "$version" "$to/current"
echo "AccessKit is in $to/current. Build with PKG_CONFIG_PATH=$to/current/lib/pkgconfig."
echo "The unpacked release is left in $work and can be removed."
