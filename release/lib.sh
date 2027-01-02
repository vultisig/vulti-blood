# release/lib.sh: sourced by every build and packaging script. It gives them
#   the version and build number          release/version   VB_VERSION VB_BUILD
#   the compiler, toolkit and tool pins   release/pins      VB_PIN_<NAME>
#   the build switch                      VB_KIND=test (default) | release
#   what an app is called                 from the environment in a release build, with no default
# A release build is for people. It stops, with a message that names what is missing, when
#   an identifier, team or name is not set, or is a lab's, or is the released app's (decision 73: separate apps);
#   the checkout is not clean, or the compiler is not the pinned one.
# It never signs for distribution, notarizes or uploads: those are the owner's steps (reports/production/release-steps.md).
#
#   vb_root=<the checkout>; . "$vb_root/release/lib.sh"
#   vb_release && ...            true in a release build
#   vb_id VULTI_BUNDLE_ID org.vulti.blood.screens     the value: the environment's, or in a test build the lab's
#   vb_epoch                     SOURCE_DATE_EPOCH: the commit's time, so that the same commit gives the same bytes
: "${vb_root:?the caller sets vb_root to the checkout before it reads release/lib.sh}"
vb_die() { echo "release: $*" >&2; exit 64; }
vb_read() { # FILE PREFIX: NAME=value lines alone; nothing is run
    while IFS= read -r l; do
        case $l in [A-Z]*=*) n=${l%%=*} v=${l#*=}
            case $n in *[!A-Z0-9_]*) vb_die "$1: bad name $n" ;; esac
            case $v in *[!A-Za-z0-9._:/+-]*) vb_die "$1: bad value for $n" ;; esac
            eval "$2$n=\$v" ;;
        esac
    done < "$1"
}
# A Mac older than macOS 15 has shasum alone.
command -v sha256sum > /dev/null 2>&1 || sha256sum() { shasum -a 256 "$@"; }
vb_read "$vb_root/release/version" VB_
vb_read "$vb_root/release/pins" VB_PIN_
case $VB_VERSION in [1-9][0-9].[1-9]|[1-9][0-9].[1-9][0-9]|[1-9][0-9].[1-9][0-9][0-9]) ;; *) vb_die "release/version: VERSION is $VB_VERSION, not YY.BUILD" ;; esac
case $VB_BUILD in ''|0*|*[!0-9]*) vb_die "release/version: BUILD is $VB_BUILD, not a whole number from 1" ;; esac
[ "$VB_BUILD" = $((1000 * ${VB_VERSION%%.*} - 21600 + ${VB_VERSION#*.})) ] || vb_die "release/version: BUILD is $VB_BUILD, not 1000 * YY - 21600 + the second part of VERSION $VB_VERSION"
VB_KIND=${VB_KIND:-test}
case $VB_KIND in test|release) ;; *) vb_die "VB_KIND is $VB_KIND: test or release" ;; esac
export VB_KIND VB_VERSION VB_BUILD
vb_release() { [ "$VB_KIND" = release ]; }
# VB_PACKAGED=yes: what is built goes into a package, a test one too, and Blood leaves out the text that a trap would print (`--strip-blame`, decision 116):
# file, line and name of each place that can trap, a tenth of a program, which our apps print nowhere (decision 63). The scripts that package set it; a suite, a
# walk or a fuzzer that builds for itself does not, and keeps the text. A release build always has it. The kind of a trap stays, and its exit code.
case ${VB_PACKAGED:-} in ''|yes) ;; *) echo "release: VB_PACKAGED is $VB_PACKAGED: yes, or not set" >&2; exit 64 ;; esac
if vb_release; then VB_PACKAGED=yes; export VB_PACKAGED; fi

# Names a release build may not carry: the labs' and the released app's.
# REPLACES_RELEASED=yes, set by the owner alone (decision 74): this build takes the released app's place, so the released app's names are the ones
# wanted and are let through. Without it they are refused (decision 73: separate apps). A lab's name is refused always.
# What a cryptographer has yet to read is in no release build: the direct way (reports/net/iroh/path-nonce.md) and, where there is such a switch, all ways at once.
vb_unread_off() { # THE RELEASE BUILD'S build_kind.blood
    grep -q 'const IROH_DIRECT' "$1" || vb_die "$1 does not say whether iroh may go directly"
    for vb_x in IROH_DIRECT WAYS; do
        ! grep "const $vb_x\\b" "$1" | grep -qvx "pub const $vb_x: bool = false" || vb_die "$vb_x is on in a release build, and waits for a cryptographer (reports/net/iroh/path-nonce.md)"
    done
}
vb_replaces() { [ "${REPLACES_RELEASED:-}" = yes ]; }
# The Mac's dry run of that build: the same but for the names, the team and the setup links (release/names.py, VB_DRY_RUN=yes; release/mac.sh).
vb_dry() { vb_release && [ "${VB_DRY_RUN:-}" = yes ]; }
# VULTI_REVIEWED=yes, set by the owner alone, after a cryptographer's sign-off: the words "no outside cryptographer has reviewed it" leave a release build's
# package texts. Without it they stay.
vb_reviewed() { vb_release && [ "${VULTI_REVIEWED:-}" = yes ]; }
vb_lab() { # VALUE: true if it is a lab's or (unless this build replaces it) the released app's
    case $1 in
        *[Ss]creens*|*.lab|*.lab.*|*[Pp]review*|*.probe*|*.test|*.test.*|*ondevice*|*restoremac*|*243DQ8379V*) return 0 ;;
    esac
    ! vb_replaces || return 1
    case $1 in
        org.vulti.app|org.vulti.app.*|org.vulti.mac|org.vulti.mac.*|group.org.vulti.app.*|*.org.vulti.shared|com.vulti.app|com.vulti.host|vulti@vulti.app|vulti|Vulti|org.vulti.desktop*) return 0 ;;
        lpoabbcehnneneflmhfkmfahdhieedgm|cdjidhmjomifpbpcpkfaafcplpjeffge|6[fF]3[bB]1[dD]2[eE]-*) return 0 ;;
    esac
    return 1
}
vb_id() { # NAME LAB-VALUE [what it is]
    eval "v=\${$1:-}"
    if vb_release; then
        [ -n "$v" ] || vb_die "$1 is not set${3:+ ($3)}. A release build takes every name from the environment: release/README.md"
        # The dry run is signed for the Macs of whoever tries it: their own team, the lab's among them, and never the released app's.
        if [ "$1" = VULTI_TEAM ] && vb_dry; then
            [ "$v" != 5BP27CHH4Y ] || vb_die "VULTI_TEAM=$v is the released app's team: not for a dry run"
            printf '%s\n' "$v"; return
        fi
        # With another team its key group and app group are others: it would find nothing of the released app, and begin as a new device.
        if [ "$1" = VULTI_TEAM ] && vb_replaces && [ "$v" != 5BP27CHH4Y ]; then vb_die "REPLACES_RELEASED=yes, and VULTI_TEAM=$v is not the released app's team"; fi
        vb_lab "$v" && vb_die "$1=$v is a lab's name or the released app's; a release build has its own (decision 73), or says REPLACES_RELEASED=yes (decision 74)"
    else
        [ -n "$v" ] || v=$2
    fi
    printf '%s\n' "$v"
}
# vb_name KEY: a name an installed app is found by (NAME ID SHARED SAFARI ACCOUNTS HOST TEAM PHONE_ID …), for this kind of build. The release names are
# the constants of blood/ui_app/core/own_name.blood; a test build gets trial names derived from them. release/names.py is the one function; ask it.
vb_name() { python3 "$vb_root/release/names.py" --say "$1" || exit 64; }
# For every C and Objective-C compiler that a packaging script starts itself: what is a test's stands in `#ifndef VB_RELEASE`.
vb_cflags() { ! vb_release || echo -DVB_RELEASE -DUI_RELEASE; }
# The same commit, the same time in every file a package holds.
vb_epoch() { git -C "$vb_root" log -1 --format=%ct "${VB_REV:-HEAD}"; }
# A release build is of a commit, not of what lies in the folder.
vb_clean() {
    vb_release || return 0
    [ -z "${VB_GATE:-}" ] || return 0     # release/gate.sh: a check of the switch, not a build for anyone
    [ -z "$(git -C "$vb_root" status --porcelain)" ] || vb_die "the checkout has changes; a release build is of a commit"
}
# The compiler on the path is the pinned one: by version always, by SHA-256 where the pin has one for this machine.
vb_compiler() {
    b=$(command -v blood) || vb_die "no blood on the path; release/tools.sh blood makes the pinned one"
    said=$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 "$b" --version)
    case $said in "blood $VB_PIN_BLOOD "*) ;; *)
        if vb_release && [ -z "${VB_REHEARSAL:-}" ]; then vb_die "$b is '$said'; the pin is $VB_PIN_BLOOD (release/pins)"; fi
        echo "release: $b is '$said', the pin is $VB_PIN_BLOOD: a test build only" >&2 ;;
    esac
    if vb_release && [ -z "${VB_REHEARSAL:-}" ] && [ -z "${VB_PIN_BLOOD_COMPILER:-}${VB_PIN_BLOOD_COMPILER_SHA256:-}" ]; then
        vb_die "release/pins names no compiler yet (awaiting the announced commit and SHA-256): only a rehearsal can be built (VB_REHEARSAL=1)"
    fi
    if vb_release && [ -z "${VB_REHEARSAL:-}" ] && [ "$(uname -sm)" = "Linux x86_64" ] && [ -n "${VB_PIN_BLOOD_COMPILER_SHA256:-}" ]; then
        [ "$(sha256sum < "$(readlink -f "$b")" | cut -c1-64)" = "$VB_PIN_BLOOD_COMPILER_SHA256" ] || vb_die "$b is not the pinned compiler's bytes (release/pins)"
    fi
    vb_std
}
# vb_std_said: which std a store was built from: the names under STORE/k2-std, with blanks between; "none" where there is no store.
vb_std_said() { if [ -d "${BLOOD_STD_STORE:-/nonexistent}/k2-std" ]; then ls "$BLOOD_STD_STORE/k2-std" | tr '\n' ' ' | sed 's/ $//'; else echo none; fi; }
# vb_std_sources: the digest of the std's own files that the store holds, the same on every host (release/std.py); "unread" where it cannot be read.
vb_std_sources() { python3 -B "$vb_root/release/std.py" "${BLOOD_STD_STORE:-/nonexistent}" 2> /dev/null || echo unread; }
# The std of a release build is the pinned compiler's own and no other (release/pins: BLOOD_STD_SOURCES): a store built from another tree, the toolkit's
# above all, has another std. A rehearsal keeps the store it was given, and says which in BUILT-WITH.
vb_std() {
    vb_release || return 0
    [ -z "${VB_REHEARSAL:-}" ] || return 0
    [ -n "${VB_PIN_BLOOD_STD_SOURCES:-}" ] && [ -n "${VB_PIN_BLOOD_STD_KEY:-}" ] || vb_die "release/pins names no std (BLOOD_STD_SOURCES, BLOOD_STD_KEY)"
    [ -n "${BLOOD_STD_STORE:-}" ] || vb_die "BLOOD_STD_STORE is not set: the std store built by the pinned compiler from its own tree"
    said=$(vb_std_sources)
    [ "$said" = "$VB_PIN_BLOOD_STD_SOURCES" ] || vb_die "BLOOD_STD_STORE=$BLOOD_STD_STORE was built from another std ($said), not the pinned compiler's own (release/pins: BLOOD_STD_SOURCES). Build it with the pinned compiler in a checkout of the compiler's commit, not the toolkit's"
    # Its name says which compiler made it, too; the pin is Linux's.
    [ "$(uname -sm)" = "Linux x86_64" ] || return 0
    said=$(vb_std_said)
    [ "$said" = "$VB_PIN_BLOOD_STD_KEY" ] || vb_die "BLOOD_STD_STORE=$BLOOD_STD_STORE has the name '$said': the std is right, but another compiler than the pinned one built it (release/pins: BLOOD_STD_KEY)"
}
# What makes the machine code (release/pins: LIBLLVM, COMPILER_CC, CLANG, LLD). Blood takes the newest libLLVM and clang a machine has, and other ones
# give other code than was counted and read: a release build names them, and stops where they are not the pinned ones. A script that needs another
# C compiler for its C (the Linux toolkit: #embed; Windows: the cross clang) sets BLOOD_CC itself, after this, and says so in BUILT-WITH.
# vb_held FILE SHA256 NAME: the file has the pinned bytes, or the build stops; an empty pin stops it too. For every tool of release/pins' table.
vb_held() {
    [ -n "$2" ] || vb_die "release/pins names no SHA-256 for $3"
    [ -f "$1" ] || vb_die "$1 is not there (release/pins: $3)"
    [ "$(sha256sum < "$1" | cut -c1-64)" = "$2" ] || vb_die "$1 is not the pinned bytes (release/pins: $3)"
}
# vb_loads PROGRAM LIBRARY...: the starter loads these very files (a held library is no use if another one is found first).
vb_loads() {
    p=$1; shift; got=$(ldd "$p" | awk '{print $3}' | while read -r f; do [ -z "$f" ] || readlink -f "$f"; done)
    for l; do printf '%s\n' "$got" | grep -qxF "$(readlink -f "$l")" || vb_die "$p does not load $l (release/pins)"; done
}
# vb_start_files WORK SHA256 COMPILER [WORD...]: gcc's start files and libgcc that this very command would link are the pinned ones, or the build stops:
# a newer gcc on the machine is taken without a word. Says so in BUILT-WITH.
vb_start_files() {
    w_=$1 want_=$2; shift 2; [ -n "$want_" ] || vb_die "release/pins names no SHA-256 for the start files"
    first_=$("$@" --print-file-name=crtbeginS.o)
    for f_ in crtbeginS.o crtendS.o crtbegin.o crtend.o libgcc.a libgcc_eh.a; do
        [ -f "$("$@" --print-file-name=$f_)" ] || vb_die "$1 finds no $f_ (release/pins: LINUX_START_SHA256)"
    done
    got_=$(for f_ in crtbeginS.o crtendS.o crtbegin.o crtend.o libgcc.a libgcc_eh.a; do cat "$("$@" --print-file-name=$f_)"; done | sha256sum | cut -c1-64)
    [ "$got_" = "$want_" ] || vb_die "$1 would link the start files of $(dirname "$first_"), not the pinned gcc's (release/pins: LINUX_START_SHA256): build on a machine whose newest gcc is that one"
    echo "start_files=$(dirname "$first_") sha256=$got_" >> "$w_/c-compilers"
}
# vb_made_by WORK ROLE FILE: a line for BUILT-WITH on a C compiler, linker or other tool that a platform's script used (WORK/c-compilers).
vb_made_by() { echo "$2=$3 sha256=$(sha256sum < "$3" | cut -c1-64) $( ("$3" --version 2> /dev/null || true) | head -1)" >> "$1/c-compilers"; }
vb_llvm() {
    vb_release || return 0
    # release/pins' table has no row for a Mac yet: there Blood and the scripts take what they take for a test build, and BUILT-WITH says what that was (release/mac.sh).
    [ "$(uname -s)" != Darwin ] || return 0
    [ -f "$VB_PIN_LIBLLVM" ] || vb_die "$VB_PIN_LIBLLVM is not there (release/pins: LIBLLVM, $VB_PIN_LIBLLVM_PACKAGE)"
    [ "$(sha256sum < "$VB_PIN_LIBLLVM" | cut -c1-64)" = "$VB_PIN_LIBLLVM_SHA256" ] || vb_die "$VB_PIN_LIBLLVM is not the pinned library's bytes (release/pins)"
    [ -x "$VB_PIN_COMPILER_CC" ] || vb_die "$VB_PIN_COMPILER_CC is not there (release/pins: COMPILER_CC)"
    [ "$(readlink -f "$VB_PIN_COMPILER_CC")" = "$VB_PIN_COMPILER_CC_FILE" ] || vb_die "$VB_PIN_COMPILER_CC does not lead to $VB_PIN_COMPILER_CC_FILE (release/pins)"
    vb_held "$VB_PIN_COMPILER_CC_FILE" "$VB_PIN_COMPILER_CC_SHA256" COMPILER_CC
    vb_held "$VB_PIN_COMPILER_LIBCLANG" "$VB_PIN_COMPILER_LIBCLANG_SHA256" COMPILER_LIBCLANG; vb_held "$VB_PIN_COMPILER_LIBLLVM" "$VB_PIN_COMPILER_LIBLLVM_SHA256" COMPILER_LIBLLVM
    vb_loads "$VB_PIN_COMPILER_CC_FILE" "$VB_PIN_COMPILER_LIBCLANG" "$VB_PIN_COMPILER_LIBLLVM"
    BLOOD_RELEASE_CC=libllvm; BLOOD_LIBLLVM=$VB_PIN_LIBLLVM; BLOOD_CC=${BLOOD_CC:-$VB_PIN_COMPILER_CC}; BLOOD_TOOLCHAIN_AUTO=0
    export BLOOD_RELEASE_CC BLOOD_LIBLLVM BLOOD_CC BLOOD_TOOLCHAIN_AUTO
}
# The toolkit of a release build is release/pins' and no script's own: every workspace script takes UI_REV when it is set, so it is set here, over
# whatever the environment or a script's own line for this compiler says (the wasm session: a workspace script still named an older commit and
# nothing stopped it). A rehearsal keeps what it was given: its compiler may be one the pinned toolkit does not build with.
vb_toolkit() {
    vb_release || return 0
    [ -z "${VB_REHEARSAL:-}" ] || return 0
    [ -n "${VB_PIN_BLOOD_UI:-}" ] || vb_die "release/pins names no toolkit (BLOOD_UI)"
    unset UI_TREE; UI_REV=$VB_PIN_BLOOD_UI; export UI_REV
}
# What this build was made with, a line each: written beside the packages (BUILT-WITH), and release/check.py holds it against release/pins.
vb_built_with() {
    b=$(command -v blood 2> /dev/null || true)
    echo "commit=$(git -C "$vb_root" rev-parse HEAD)"
    echo "version=$VB_VERSION build=$VB_BUILD kind=$VB_KIND"
    [ -z "$b" ] || echo "blood=$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 "$b" --version) sha256=$(sha256sum < "$(readlink -f "$b")" | cut -c1-64)"
    echo "libllvm=${BLOOD_LIBLLVM:-the newest on the machine} sha256=$([ -f "${BLOOD_LIBLLVM:-/nonexistent}" ] && sha256sum < "$BLOOD_LIBLLVM" | cut -c1-64)"
    echo "release_cc=${BLOOD_RELEASE_CC:-what Blood chooses}"
    echo "crash_text=$([ "${VB_PACKAGED:-}" = yes ] && echo none || echo "in it")"
    echo "std=$(vb_std_said)"
    echo "std_sources=$([ "$(vb_std_said)" = none ] && echo none || vb_std_sources)"
    echo "host=$(uname -sm)"
    echo "toolkit=${UI_REV:-what each script chose}"
    # What the platform's script says it compiled and linked its C with (vb_made_by); where it says nothing, what this shell would have given Blood,
    # which is NOT proof of what a script that sets BLOOD_CC itself used.
    if [ -s "${1:-/nonexistent}" ]; then cat "$1"; else
        echo "cc=${BLOOD_CC:-cc of the machine} $( (${BLOOD_CC:-cc} --version 2> /dev/null || true) | head -1) (this shell's; the platform's script named none)"
    fi
}
