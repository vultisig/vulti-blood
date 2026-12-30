#!/bin/bash
# Use the bundled client/server setup. Only loopback and peer modes open sockets,
# on localhost. The driver test needs the fixture server port 4433.
# Every other port is ephemeral. The peers exchange setup packets too.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
compiler=${1:?provide the local Blood compiler checkout}
shift
peers=0
unset IROH_TEST_ROLE
app=0
relay=0
consumer=0
recovery=0
dual=0
short=0
rejoin=0
reconnect=0
outage=0
replay=0
drivers=0
loop=0
if [ "${1:-}" = --consumer ]; then consumer=1; relay=1; app=1; shift
elif [ "${1:-}" = --consumer-drivers ]; then peers=1; app=1; consumer=1; rejoin=1; reconnect=1; outage=1; drivers=1; shift
elif [ "${1:-}" = --consumer-replay ]; then peers=1; app=1; consumer=1; rejoin=1; reconnect=1; outage=1; replay=1; shift
elif [ "${1:-}" = --consumer-outage ]; then peers=1; app=1; consumer=1; rejoin=1; reconnect=1; outage=1; shift
elif [ "${1:-}" = --consumer-reconnect ]; then peers=1; app=1; consumer=1; rejoin=1; reconnect=1; shift
elif [ "${1:-}" = --consumer-rejoin ]; then peers=1; app=1; consumer=1; rejoin=1; shift
elif [ "${1:-}" = --consumer-short ]; then peers=1; app=1; consumer=1; dual=1; short=1; shift
elif [ "${1:-}" = --consumer-dual ]; then peers=1; app=1; consumer=1; dual=1; shift
elif [ "${1:-}" = --consumer-recovery ]; then peers=1; app=1; consumer=1; recovery=1; shift
elif [ "${1:-}" = --consumer-peers ]; then peers=1; app=1; consumer=1; shift
elif [ "${1:-}" = --peers ]; then peers=1; shift
elif [ "${1:-}" = --consumer-loopback ]; then consumer=1; loop=1; app=1; shift
elif [ "${1:-}" = --relay ]; then relay=1; app=1; shift
elif [ "${1:-}" = --loopback ]; then loop=1; app=1; shift
elif [ "${1:-}" = --app ]; then app=1; shift; fi
if [ "$#" -gt 1 ]; then exit 2; fi
if [ "$#" = 1 ] && [ "${1:-}" != --release ]; then exit 2; fi
# Avoid a fixed-port conflict on Linux. A successful bind by the
# server child in this private run is still required on every host.
if [ "$drivers" = 1 ]; then
    for table in /proc/net/udp /proc/net/udp6; do
        if [ -r "$table" ] && grep -qE '^[[:space:]]*[0-9]+: [A-Fa-f0-9]+:1151 ' "$table"; then
            echo 'Skipping driver test because UDP port 4433 is already in use.' >&2
            exit 77
        fi
    done
fi
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-endpoint.XXXXXXXX")
printf 'Offline endpoint workspace %s\n' "$dir"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=1
blood --version
mkdir -p "$dir/blood/net/iroh"
cp -R "$root/blood/net/iroh/quic" "$dir/blood/net/iroh/"
cp -R "$root/blood/net/tls" "$dir/blood/net/"
cp -R "$root/blood/mlkem" "$dir/blood/"
git -C "$compiler" archive f81cf33ecc0d7737615fbbd2ed188653fbaedafd pkg/verify | tar -x -C "$dir"
cd "$dir"
# Resolve only the test dependency from the pinned local compiler.
sed -i 's#name: "verify", source: .Blood#name: "verify", source: .Path { path: "../../../../pkg/verify" }#' blood/net/iroh/quic/package.blood
printf 'Workspace { toolchain: "0.0.25", members: ["blood/net/iroh/quic", "blood/net/tls", "blood/mlkem", "pkg/verify"] }\n' >workspace.blood
case_name="our client and our server agree"
grep -qF "test \"$case_name\"" blood/net/iroh/quic/endpoint_net_tests.blood
if [ "$peers" = 1 ]; then
    q=blood/net/iroh/quic
    sed -i 's/^    test_caps: \[.Scheduler\]/    test_caps: [.Scheduler, .Net, .Clock, .Process, .Env]/' "$q/package.blood"
    cp "$here/peers.blood" "$q/app_peer_tests.blood"
    case_name="independent endpoint processes exchange streams over localhost UDP"
fi
if [ "$app" = 1 ]; then
    # The factory is private to bquic tests. Place test-only copies of
    # the adapter under its namespace to avoid a circular test dependency.
    cp -R "$root/blood/net/iroh/node" blood/net/iroh/
    sed -i 's#"blood/net/iroh/quic"#"blood/net/iroh/node", "blood/net/iroh/quic"#' workspace.blood
    q=blood/net/iroh/quic
    # Test helpers providing the queue owner need Clock at package
    # scope. Mirror the app worker capabilities in the disposable copy.
    sed -i 's/^    caps: \[.Fs\]/    caps: [.Fs, .Clock, .Scheduler]/; s#^    deps: \[#    deps: [Dep { name: "iroh_node", source: .Path { path: "../node" }, caps: [.Clock] }, #' "$q/package.blood"
    for file in "$root"/blood/net/iroh/stream/*.blood "$root"/blood/net/iroh/server/{session,established}.blood; do
        name=$(basename "$file" .blood)
        if [ "$name" = package ]; then continue; fi
        sed -e 's/^namespace iroh_/namespace bquic.iroh_/' -e 's/iroh_stream\./bquic.iroh_stream./g' "$file" >"$q/app_${name}_tests.blood"
    done
    cp "$here/app_bridge.blood" "$q/app_bridge_tests.blood"
    case_name="established app frames cross the original in-memory endpoint"
fi
if [ "$loop" = 1 ]; then
    # Keep one shared app test. Add a paired UDP hop between the
    # original fixture's transmission and delivery functions.
    sed -i 's/^    caps: \[.Fs, .Clock, .Scheduler\]/    caps: [.Fs, .Clock, .Scheduler, .Net]/' "$q/package.blood"
    cp "$here/loopback.blood" "$q/app_loopback_tests.blood"
    case_name="established app frames cross paired localhost UDP sockets"
    sed -i -e 's/^priv fn app_flight(mut n:/priv fn app_flight(mut pair: AppLoop, mut n:/' \
        -e '/^priv fn app_flight/s/needs { std.sys.Clock }/needs { std.sys.Clock, std.sys.Net }/' \
        -e 's/app_flight(mut n,/app_flight(mut pair, mut n,/g' \
        -e 's/!step(mut no_chance(), mut n)/!advance_app_loop(mut pair, mut n)/' \
        -e 's/cross the original in-memory endpoint/cross paired localhost UDP sockets/' \
        -e '/^        assert run_net/a\        let pair = open_app_loop()?\n        defer close_app_loop(move pair)' \
        -e '/^            assert n.faults/i\            assert pair.up > 0 \&\& pair.down > 0' "$q/app_bridge_tests.blood"
    grep -qF 'advance_app_loop(mut pair, mut n)' "$q/app_bridge_tests.blood"
    grep -qF 'assert pair.up > 0 && pair.down > 0' "$q/app_bridge_tests.blood"
fi
if [ "$relay" = 1 ]; then
    # Data messages only. Keep login, live networking and discovery out
    # of the disposable test package.
    r=blood/net/iroh/relay
    mkdir "$r"
    cp "$root"/blood/net/iroh/relay/{package,frames}.blood "$here/packet_route.blood" "$r/"
    sed -i 's#"blood/net/iroh/node"#"blood/net/iroh/relay", "blood/net/iroh/node"#' workspace.blood
    sed -i 's#^    deps: \[#    deps: [Dep { name: "iroh_relay", source: .Path { path: "../relay" }, caps: [] }, #' "$q/package.blood"
    cp "$here/relay_path.blood" "$q/app_relay_tests.blood"
    case_name="established app frames cross an in-memory relay packet fixture"
    sed -i -e 's/^priv fn app_flight(mut n:/priv fn app_flight(mut path: RelayPath, mut n:/' \
        -e 's/app_flight(mut n,/app_flight(mut path, mut n,/g' \
        -e 's/!step(mut no_chance(), mut n)/!advance_relay(mut path, mut n)/' \
        -e 's/cross the original in-memory endpoint/cross an in-memory relay packet fixture/' \
        -e 's/\.Sync, id, event, true)/.Sync, id, event, false)/' \
        -e 's/tx.outgoing_path(id, stream, .Some(true))/tx.outgoing_path(id, stream, .Some(false))/' \
        -e '/^        assert run_net/a\        let path = RelayPath {}' \
        -e '/^            assert n.faults/i\            assert path.up > 0 \&\& path.down > 0\n            assert guest.way("local-only") == "relay" \&\& host.way("local-only") == "relay"' "$q/app_bridge_tests.blood"
    grep -qF 'advance_relay(mut path, mut n)' "$q/app_bridge_tests.blood"
    grep -qF 'assert path.up > 0 && path.down > 0' "$q/app_bridge_tests.blood"
fi
if [ "$consumer" = 1 ]; then
    # Use the same unmodified app slice as the worker consumer harness.
    # Replace only the synthetic payload calls in the selected bridge.
    bash "$here/../server/consumer.sh" "$root" --packages
    sed -i 's#"pkg/verify"#"pkg/verify", "app", "key_shares"#' workspace.blood
    sed -i 's#^    test_deps: \[#    test_deps: [Dep { name: "app", source: .Path { path: "../../../../app" }, caps: [] }, #' "$q/package.blood"
    cp "$here/open_messages.blood" "$q/app_open_messages_tests.blood"
    case_name="app open errors cross QUIC and relay packets in both directions"
    if [ "$loop" = 1 ] || [ "$peers" = 1 ]; then
        case_name="app open errors cross QUIC on localhost UDP in both directions"
        # Both endpoints now report the direct route. Check a transition
        # away from the previously reported relay on the guest side.
        sed -i -e 's/!= "relay"/!= "direct"/' -e 's/turned("direct")/turned("relay")/' "$q/app_open_messages_tests.blood"
        grep -qF 'way(channel.sid) != "direct"' "$q/app_open_messages_tests.blood"
        grep -qF 'channel.turned("relay")' "$q/app_open_messages_tests.blood"
    fi
    sed -i -E \
        -e "s/^test .*/test \"$case_name\" {/" \
        -e 's/let [.]Some\((guest|host)\) =/let .Some(\1_owner) =/' \
        -e 's/defer \{ let _ = (guest|host)[.]close\(\) \}/let \1 = std.sync.Shared.new_mutex<bquic.iroh_server.Established>(move \1_owner)\n            defer { \1.release_mutex_with { move side => { let _ = side.close() } } }/' \
        -e 's/assert guest.send\(.*/provide { OpenFrames(guest) } { assert send_open_error(false, "A") }/' \
        -e 's/assert host.send\(.*/provide { OpenFrames(host) } { assert send_open_error(true, "B") }/' \
        -e 's/(guest|host)[.]finish\(\)/\1.with_mutex({ mut side => side.finish() })/' \
        -e 's/assert app_reply\(mut host,.*/provide { OpenFrames(host) } { assert read_open_error(true, "A") }/' \
        -e 's/assert app_reply\(mut guest,.*/provide { OpenFrames(guest) } { assert read_open_error(false, "B") }/' \
        -e '/assert guest.way\(/d' "$q/app_bridge_tests.blood"
    test "$(grep -c 'assert send_open_error(' "$q/app_bridge_tests.blood")" = 2
    test "$(grep -c 'assert read_open_error(' "$q/app_bridge_tests.blood")" = 2
fi
if [ "$peers" = 1 ] && [ "$consumer" = 1 ]; then
    # The child launcher and isolated port exchange are shared. Instead
    # of the echo workload, connect first and give each app its own hub.
    case_name="open app frames cross independent QUIC processes over localhost UDP"
    sed -i 's/^    caps: \[.Fs, .Clock, .Scheduler\]/    caps: [.Fs, .Clock, .Scheduler, .Net]/' "$q/package.blood"
    cp "$here/peer_app.blood" "$q/app_peer_exchange_tests.blood"
    cp "$here/open_recovery.blood" "$q/app_recovery_tests.blood"
    cp "$here/peer_dual.blood" "$q/app_peer_dual_tests.blood"
    if [ "$rejoin" = 1 ]; then
        case_name="sync retries and retires two app streams between localhost peers"
        cp "$here/rejoin.blood" "$q/app_rejoin_tests.blood"
        cp "$here/take_departing.blood" "$q/app_take_departing_tests.blood"
        for name in retry sync_sessions; do
            sed -e 's/^namespace iroh_/namespace bquic.iroh_/' -e 's/iroh_stream\./bquic.iroh_stream./g' "$root/blood/net/iroh/server/$name.blood" >"$q/app_${name}_tests.blood"
        done
        sed -n '
            1,/^pub struct Tries {/p
            /^pub struct Tries {/,/^}/ { /^pub struct Tries {/!p; }
            /^pub fn Tries.note(/,/^}/p
            /^pub fn Tries.keep(/p
        ' "$root/blood/ui_app/core/tries.blood" >app/tries.blood
    elif [ "$dual" = 1 ]; then
        case_name="separate QR and sync streams share one connection between localhost peers"
        sed -i 's/^priv const TEST_DUAL: bool = false$/priv const TEST_DUAL: bool = true/' "$q/app_peer_exchange_tests.blood"
        grep -qF 'priv const TEST_DUAL: bool = true' "$q/app_peer_exchange_tests.blood"
        if [ "$short" = 1 ]; then
            case_name="sync survives a truncated QR reply on the same localhost QUIC connection"
            sed -i 's/^priv const TEST_SHORT: bool = false$/priv const TEST_SHORT: bool = true/' "$q/app_peer_dual_tests.blood"
            grep -qF 'priv const TEST_SHORT: bool = true' "$q/app_peer_dual_tests.blood"
        fi
    elif [ "$recovery" = 1 ]; then
        case_name="open app messages survive QUIC loss and reordering across localhost peers"
        sed -i 's/^priv const TEST_RECOVERY: bool = false$/priv const TEST_RECOVERY: bool = true/' "$q/app_peer_exchange_tests.blood"
        grep -qF 'priv const TEST_RECOVERY: bool = true' "$q/app_peer_exchange_tests.blood"
    fi
    sed -i -e '/^            defer wipe_net(move n)/q' \
        -e "s/^test .*/test \"$case_name\" {/" \
        -e 's/provide { std.sys.Host }/provide { std.sys.Host, std.sys.Threads.Live, std.tasks.PoolTasks }/' "$q/app_peer_tests.blood"
    cat >>"$q/app_peer_tests.blood" <<'PEERS'
            if client { join(mut n, App {}, Limits {}, 0)? }
            let remote = std.sys.SocketAddr.localhost(target)
            assert connect_for_app(mut n, client, fd, remote)?
            assert exchange_open(mut n, client, fd, remote)
            assert n.faults.is_empty() && n.host.faults.is_empty()
            std.sys.Fs.write("$role.done", [1u8])?
        }
    }
}
PEERS
    if [ "$reconnect" = 1 ]; then
        case_name="automatic sync reconnects over fresh localhost endpoints"
        cp "$here/reconnect.blood" "$q/app_reconnect_tests.blood"
        if [ "$outage" = 1 ]; then
            case_name="guest retries after the first localhost endpoint disappears without a reply"
            cp "$here/outage.blood" "$q/app_outage_tests.blood"
            cp "$here/reply_probe.blood" "$q/app_reply_probe_tests.blood"
            if [ "$drivers" = 1 ]; then
                case_name="native drivers retry a silent app request on localhost without changing rounds"
                bash "$here/../server/inbox.sh" "$root"
                cp "$here/native_drivers.blood" "$q/app_native_drivers_tests.blood"
                for file in "$root"/blood/net/iroh/server/{client,server,sync_driver}.blood "$root"/blood/net/iroh/datagram/{io,driver}.blood; do
                    name=$(basename "$file" .blood)
                    sed -e 's/^namespace iroh_/namespace bquic.iroh_/' -e 's/iroh_stream\./bquic.iroh_stream./g' -e 's/iroh_datagram\./bquic.iroh_datagram./g' "$file" >"$q/app_${name}_tests.blood"
                done
            elif [ "$replay" = 1 ]; then
                case_name="a delayed reader gets one reply after a localhost QUIC retransmission"
                sed -i 's/^priv const DELAY_READER: bool = false$/priv const DELAY_READER: bool = true/' "$q/app_reply_probe_tests.blood"
                grep -qF 'priv const DELAY_READER: bool = true' "$q/app_reply_probe_tests.blood"
            fi
            sed -e 's/^namespace iroh_/namespace bquic.iroh_/' -e 's/iroh_stream\./bquic.iroh_stream./g' "$root/blood/net/iroh/server/sync_guest.blood" >"$q/app_sync_guest_tests.blood"
        fi
        sed -i -e '/^            let client = role/,$d' -e "s/^test .*/test \"$case_name\" {/" "$q/app_peer_tests.blood"
        cat >>"$q/app_peer_tests.blood" <<'RECONNECT'
            assert reconnect(role == "client")?
            std.sys.Fs.write("$role.done", [1u8])?
        }
    }
}
RECONNECT
        if [ "$drivers" = 1 ]; then
            sed -i 's/assert reconnect(/assert exercise_drivers(/' "$q/app_peer_tests.blood"
            grep -qF 'assert exercise_drivers(role == "client")?' "$q/app_peer_tests.blood"
        elif [ "$outage" = 1 ]; then
            sed -i 's/assert reconnect(/assert exercise_outage(/' "$q/app_peer_tests.blood"
            grep -qF 'assert exercise_outage(role == "client")?' "$q/app_peer_tests.blood"
        else
            grep -qF 'assert reconnect(role == "client")?' "$q/app_peer_tests.blood"
        fi
    elif [ "$rejoin" = 1 ]; then
        sed -i 's/assert exchange_open(/assert rejoin(/' "$q/app_peer_tests.blood"
        grep -qF 'assert rejoin(mut n, client, fd, remote)' "$q/app_peer_tests.blood"
    fi
fi
blood test bquic -k "$case_name" "$@" </dev/null 2>&1 | tee result
grep -q 'picked=1 executed=1 passed=1 failed=0 skipped=0 refused=0' result
