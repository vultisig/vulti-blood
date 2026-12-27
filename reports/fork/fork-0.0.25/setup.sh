#!/bin/bash
# setup.sh [fork|plain]: builds the compiler with upstream's own 0.0.23, as upstream's seed.json says. plain: v0.0.25 without our commits.
set -eu; R=${R:-/opt/b25} C=${1:-fork}; mkdir -p $R/seed $R/$C; cd $R
if [ ! -x seed/blood ]; then
 curl -fsSL -o seed.tgz https://github.com/anomalyco/blood/releases/download/v0.0.23/blood-0.0.23-linux-x86_64.tar.gz
 echo "22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a  seed.tgz" | sha256sum -c
 tar xzf seed.tgz -C seed; f=$(find seed -name blood -type f -perm -u+x | head -1); [ "$f" = seed/blood ] || ln -s "$(pwd)/$f" seed/blood
fi
[ -d src-$C ] || git clone -q --branch vulti/all-0.0.25 https://github.com/vultisig/blood src-$C
[ $C = fork ] || git -C src-$C checkout -q 427981f4d5a53da52eaa1f70b75170bd23c2de46      # v0.0.25
unset BLOOD_STD_STORE BLOOD_DB BLOOD_LTO BLOOD_CC BLOOD_CPU BLOOD_RELEASE_CC; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-3}
cd src-$C; git log -1 --format='%H %s'
BLOOD_CACHE_DIR=$R/cache-seed $R/seed/blood build --dev blood.drive.main -o $R/$C/blood
BLOOD_CACHE_DIR=$R/use/$C $R/$C/blood build --std-store $R/$C/std-store
$R/$C/blood --version; sha256sum $R/$C/blood
