#!/bin/sh
# Links the probe's main.m, the host copy and the Mac's renderer with the app's archive, for the simulator. Scratch only.
set -eu
S=/private/tmp/claude-501/s/190793729218/scratchpad/ios-first; U=$S/w2/pkg/ui
nice -n 15 xcrun -sdk iphonesimulator clang -target arm64-apple-ios17.4-simulator -std=c23 -fobjc-arc -Wall -Wextra -O1 \
  -I$S/w2 -I$U -I$S/host -I$U/mac main.m $S/host/BloodViewController.m $U/mac/metal_mac.m $S/w2/app.a \
  -framework UIKit -framework Metal -framework QuartzCore -framework CoreText -framework CoreGraphics -framework ImageIO \
  -framework UniformTypeIdentifiers -framework CoreVideo -framework IOSurface -framework Foundation -o app.bin
