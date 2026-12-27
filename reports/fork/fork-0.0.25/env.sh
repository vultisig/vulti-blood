# . env.sh [fork|plain]: the compiler setup.sh built, with caches of its own. Work lives in R.
R=${R:-/opt/b25}; C=${1:-fork}; export R C REPO=${REPO:-$(git rev-parse --show-toplevel)}
unset BLOOD_STD_STORE BLOOD_DB BLOOD_LTO BLOOD_CC BLOOD_CPU BLOOD_RELEASE_CC
export VB_BLOOD=0.0.25   # the build scripts refuse a version that is not the pinned one
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-3} B=$R/$C/blood BLOOD_CACHE_DIR=$R/use/$C
[ -d "$R/$C/std-store" ] && export BLOOD_STD_STORE=$R/$C/std-store
export CARGO_HOME=${CARGO_HOME:-$HOME/.cargo} RUSTUP_HOME=${RUSTUP_HOME:-$HOME/.rustup} CARGO_NET_GIT_FETCH_WITH_CLI=true
# A home whose ~/.blood/bin/blood is this compiler; the harnesses look there.
[ -f "$R/home/.blood/bin/blood" ] || { mkdir -p "$R/home/.blood/bin"; }
ln -sfn "$B" "$R/home/.blood/bin/blood"; export HOME=$R/home PATH=$R/home/.blood/bin:$CARGO_HOME/bin:$PATH
# The Rust crates name a clone of vultisig/vulti by a path of the Mac; VULTI is a clone of it here, read only.
if [ -n "${VULTI:-}" ]; then export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=url.$VULTI.insteadOf GIT_CONFIG_VALUE_0=file:///Users/dev/Dev/Vulti/vulti; fi
room() { a=$(df --output=avail -BG "$R" | tail -1 | tr -dc 0-9); [ "$a" -ge "${1:-5}" ] || { echo "STOPPED: $a GB left"; exit 3; }; }
