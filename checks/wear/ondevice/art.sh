#!/system/bin/sh
# art.sh LIBRARY [PART]     in the emulator, as root: the released engine's tests on Android's runtime, without Android's screens (reports/wear/linux.md).
# /data/local/tmp/w has a.apk (ondevice.sh), lib/arm64/ with JNA's library and the ones under test, and bridge.c built, bound over
# /system/lib64/libbinderdebug.so, since the runtime takes its bridge from the system's folder alone.
w=/data/local/tmp/w; mkdir -p $w/t/dalvik-cache; cd $w; export ANDROID_DATA=$w/t
exec dalvikvm64 -XX:NativeBridge=libbinderdebug.so -Xforce-nb-testing -Djava.library.path=$w/lib/arm64 -Djna.boot.library.path=$w/lib/arm64 \
    -Djava.io.tmpdir=$w/t -Duniffi.component.vulti_ffi.libraryOverride=$w/lib/arm64/$1 -Xmx512m -cp $w/a.apk LoopbackTestKt ${2:-cosign}
