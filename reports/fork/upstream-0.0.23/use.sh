# . use.sh <name>: picks one compiler, with a cache and std store of its own. R is where they live.
R=${R:-/opt/blood23}; export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
unset BLOOD_STD_STORE BLOOD_DB
case $1 in
  22)    B=/root/.blood/toolchains/v0.0.22/blood;;
  23)    B=$R/v0.0.23/blood;;                       # built here
  23rel) B=$R/official/v0.0.23/blood;;              # upstream's own binary
  dev)   B=$R/dev/blood;;
  f22)   B=$R/fork22/blood;;                        # vulti/all b15c6dbe
  f23)   B=$R/fork23/blood;;                        # vulti/all-0.0.23
  *) echo "which compiler?" >&2; exit 2;;
esac
export BLOOD_CACHE_DIR=$R/use/$1; mkdir -p $BLOOD_CACHE_DIR
[ -d "$(dirname $B)/std-store" ] && export BLOOD_STD_STORE="$(dirname $B)/std-store"
[ $1 = 22 ] && unset BLOOD_STD_STORE
export B; mkdir -p $R/bin/$1; ln -sf $B $R/bin/$1/blood; export PATH=$R/bin/$1:$PATH
