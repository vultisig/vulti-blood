# trypack.sh ABI LIB OUT [given]: the trial app org.vulti.blood.try, from the branch's packaging with another label and CODE as its version code
set -e; . /root/work/r27.sh; export WORDS=/home/user/vultisig/vulti/i18n/words ABI=$1 VULTI_ANDROID_ID=${TID:-org.vulti.blood.try} VULTI_APP_NAME="${TNAME:-Vulti Blood Try}"; [ "${4:-}" = given ] && export GIVEN_OUT=1
S=/root/work/r27/trysrc; rm -rf $S; mkdir -p $S/android; ln -s ${TREE:-/root/work/sheetwt}/checks $S/checks; ln -s ${TREE:-/root/work/sheetwt}/blood $S/blood; cp -R ${TREE:-/root/work/sheetwt}/android/ui_shell $S/android/; cp -R ${TREE:-/root/work/sheetwt}/release $S/; cp ${TREE:-/root/work/sheetwt}/NOTICE ${TREE:-/root/work/sheetwt}/THIRD-PARTY-NOTICES.md $S/; cp ${TREE:-/root/work/sheetwt}/.git $S/.git
sed -i "s/^BUILD=.*/BUILD=${CODE:-4401}/; s/^VERSION=.*/VERSION=$(( (${CODE:-4401}+21600)/1000 )).$(( (${CODE:-4401}+21600)%1000 ))/" $S/release/version; export SOURCE_DATE_EPOCH=$(git -C ${TREE:-/root/work/sheetwt} log -1 --format=%ct)
[ -z "$CAP" ] || sed -i "s/return \"blocked\" if/return \"allowed\" if/" $S/release/names.py; cp ${JKS:-/root/work/apk/try.jks} $3.build.jks; sh $S/android/ui_shell/apk.sh $2 $3 2>&1 | grep -vE "^Picked|^warning|^Note|^1 warn" | tail -4
B=/opt/vt/android-sdk/build-tools/36.0.0
rm -rf $3.build $3.build.jks $3.idsig
$B/aapt2 dump badging $3 | grep -E "^package|application-label:|debuggable|native-code"; $B/apksigner verify --print-certs $3 2>&1 | grep "SHA-256" | head -1; sha256sum $3
