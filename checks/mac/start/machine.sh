#!/bin/sh
sw_vers; uname -a; sysctl -n machdep.cpu.brand_string hw.ncpu hw.memsize; df -h / | tail -1; ls -d /Applications/Xcode*.app; xcodebuild -version; xcrun --sdk macosx --show-sdk-version; xcrun clang --version | head -1; node --version; python3 --version; command -v sha256sum
