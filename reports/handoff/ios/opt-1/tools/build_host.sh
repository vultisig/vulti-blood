#!/bin/sh
# usage: build_host.sh OUT ARCHIVE "CFLAGS" "LDFLAGS" [MAIN] ; scratch only
set -eu
S=/private/tmp/claude-501/s/190793729218/scratchpad/ios-opt; U=${UI:-$S/w/pkg/ui}; W=${W:-$S/w}
OUT=$1; AR=$2; CF=${3:--O1}; LF=${4:-}; MAIN=${5:-$S/a/main.m}
nice -n 15 xcrun -sdk iphonesimulator clang -target arm64-apple-ios17.4-simulator -std=c23 -fobjc-arc -Wall -Wextra $CF \
  -I$W -I$U -I$S/host -I$U/mac $MAIN ${HOSTM:-$S/host/BloodViewController.m} $U/mac/metal_mac.m $AR \
  -framework UIKit -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics -framework ImageIO \
  -framework UniformTypeIdentifiers -framework CoreVideo -framework IOSurface -framework Foundation $LF -o $OUT
