#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p outputs
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
app="$t/PhotoSort.app" 
c="$app/Contents"
icons="$t/PhotoSort.iconset"
mkdir -p "$icons" "$c/MacOS" "$c/Resources"
cp Info.plist "$c/"
if [[ -f PhotoSort.webp ]]; then
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    pixels=$((size*scale))
    sips -s format png -z "$pixels" "$pixels" PhotoSort.webp --out "$icons/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
perl - "$icons" > "$c/Resources/PhotoSort.icns" <<'PERL'
use strict;
my @types = qw(icp4 ic11 icp5 ic12 ic07 ic13 ic08 ic14 ic09 ic10);
my $data = "";
for my $n (16,32,128,256,512) {
  for my $suffix ("",'@2x') {
    open my $file, '<', "$ARGV[0]/icon_${n}x${n}${suffix}.png" or die $!;
    local $/;
    my $png = <$file>;
    $data .= pack("a4N",shift @types,8+length($png)).$png;
  }
}
print pack("a4N","icns",8+length($data)), $data;
PERL
else
  plutil -remove CFBundleIconFile "$c/Info.plist"
fi
swiftc -module-cache-path "${CLANG_MODULE_CACHE_PATH:-$t/cache}" -parse-as-library PhotoSort.swift -o "$c/MacOS/PhotoSort"
codesign -fs - "$app"
pkgbuild --component "$app" --install-location /Applications --identifier local.promit.PhotoSort.pkg --version 1.2 outputs/PhotoSort-1.2.pkg
pkgutil --expand-full outputs/PhotoSort-1.2.pkg "$t/check"
checked="$t/check/Payload/PhotoSort.app"
codesign --verify --strict --verbose "$checked"
if [[ -f PhotoSort.webp ]]; then
  cmp "$c/Resources/PhotoSort.icns" "$checked/Contents/Resources/PhotoSort.icns"
sips -g pixelWidth -g hasAlpha "$checked/Contents/Resources/PhotoSort.icns"
fi
(cd "$t" && zip -qr app.zip PhotoSort.app)
cp "$t/app.zip" outputs/PhotoSort-1.2.zip
