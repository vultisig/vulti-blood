# packover.sh CODE OUT: the take-over build for the emulator, pictures allowed
set -e; cd /root/work; rm -f $2; CAP=1 JKS=/root/work/apk/test.apk.build.jks REHEARSE_UPDATE=1 REPLACES_RELEASED=yes VULTI_BUNDLE_ID=org.vulti.app VULTI_HOST_NAME=org.vulti.app.host CODE=$1 TID=org.vulti.app TNAME=Vulti bash apk/trypack-t5.sh x86_64 ${LIB:?} $2 given 2>&1 | tail -2
