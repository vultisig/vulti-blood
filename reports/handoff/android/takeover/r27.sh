# the fork's 0.0.27, the one compiler (0dda65b32, eb60a19b…), and the pins the scripts choose themselves
. /opt/vt/env.sh; unset BLOOD_DB BLOOD_LTO BLOOD_CPU UI_TREE UI_REV BLOOD_JOBS
mkdir -p /root/work/r27/bin /root/work/r27/tmp; ln -sfn /root/work/c27/blood /root/work/r27/bin/blood
export PATH=/root/work/r27/bin:$PATH BLOOD_STD_STORE=/root/work/c27/std-store BLOOD_CACHE_DIR=/root/work/r27/cache BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_SRC=/root/work/tk ANDROID_HOME=/opt/vt/android-sdk ANDROID_NDK_HOME=/opt/vt/android-sdk/ndk/29.0.14206865
unset BLOOD_CC; export BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=/usr/lib/x86_64-linux-gnu/libLLVM.so.20.1 TMPDIR=/root/work/r27/tmp
