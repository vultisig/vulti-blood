#!/bin/sh
# Type-checks pkg/ui/mac/system_mac.inc without an SDK: the shell's own declarations are taken from
# shell_mac.m as it is, Apple's from stub-sdk. Usage: check-stub.sh <blood checkout>
set -eu
src=${1:?blood checkout}; here=$(cd "$(dirname "$0")" && pwd); tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
m=$src/pkg/ui/mac/shell_mac.m
proto() { # the first line of each named static function, as a declaration
  for f in "$@"; do grep -m1 -E "^static .*[ *]$f\(.*\{$" "$m" | sed 's/ *{.*$/;/'; done; }
one() { # one struct typedef of the shell
  awk -v n="$1" '/^typedef struct/{b=""} {b=b $0 "\n"} $0 ~ "^} " n ";"{printf "%s", b; exit}' "$m"; }
body() { sed -n "/^static .*[ *]$1(.*{\$/,/^}/p" "$m"; } # a function whole
{
  echo '#include "AppKitStub.h"'
  echo '#include "ui_abi.h"'
  echo '#include "../ui_host_abi.h"'
  echo '#include "../ui_host_table.h"'
  echo '#include "../ui_shell_core.h"'
  echo '#include "../ui_ime.h"'
  echo '#include "../ui_inbox.h"'
  echo '#include "../ui_key_hold.h"'
  echo '#define UI_SYSTEM_HAS_PLATFORM 1'
  echo '#include "../ui_system.h"'
  echo '#define START_STEP(step) ((void)0)'
  echo '#pragma clang diagnostic ignored "-Wunused-function"'
  echo '@interface UiMetalView : NSView'
  echo '@property(nonatomic) uint64_t shellHandle;'
  echo '@end'
  echo '@interface UiOverlayMetalView : NSView'
  echo '@property(nonatomic) uint64_t shellHandle;'
  echo '@end'
  echo '@interface UiAppDelegate : NSObject <NSApplicationDelegate>'
  echo '- (void)cmdQuit:(id)sender;'
  echo '@end'
  echo '@class NSToolbar, UiWinDelegate; @interface NSVisualEffectView : NSView'
  echo '@end'
  echo '@protocol Cmds'
  for s in orderFrontStandardAboutPanel hide hideOtherApplications unhideAllApplications undo redo cut copy paste selectAll performMiniaturize performZoom performClose toggleFullScreen arrangeInFront; do echo "- (void)$s:(id)sender;"; done
  echo '@end'
  echo 'typedef void *EventHandlerRef; typedef void *EventHotKeyRef; typedef unsigned OSType;'
  echo '#include <stdatomic.h>'
  sed -n '/^#define INBOX_CAP/p;/^#define MAX_HOTKEYS/p;/^#define BENCH_MAX/p;/^#define UI_OVERLAY_INLINE_CAP/p' "$m"
  one UiOverlayRect; one HotkeySlot
  sed -n '/^typedef struct MacShell {/,/^} MacShell;/p' "$m"
  sed -n '/^static UiHostTable     g_shells/,/^static UiShellWake /p' "$m"
  one LivePollScope
  echo 'static _Thread_local LivePollScope tl_live_poll;'
  proto borrow_shell inbox_push inbox_push_locked post_wakeup_event borrow_shell_for_nswindow ensure_app_initialized build_native_menus shell_clear_pointer_latch shell_now_ns shell_borrow_cleanup shell_overlay_rects_locked sync_secure_input sync_close_menu_for_key_window | sed 's/^static inline/static/' | sort -u
  sed -n '/^#define BORROW_SHELL/,/^    MacShell/p' "$m"
  echo '#include "system_mac.inc"'
  # A press while the window loses the keys: the bodies as they are.
  body shell_clear_pointer_latch; body shell_blood_holds; body shell_give_up_press
  echo 'static bool g_close_menu_tabbed, g_close_menu_desired;'
  echo '@interface UiHeldPress : NSObject'; echo '@property(nonatomic) uint64_t shellHandle;'; echo '@end'; echo '@implementation UiHeldPress'
  sed -n '/^- (void)windowDidResignKey:/,/^}/p' "$m"
  echo '@end'
} > "$tmp/check.m"
cp "$tmp/check.m" "${KEEP:-/dev/null}" 2>/dev/null || true
${CC:-clang} -std=c23 -fobjc-runtime=macosx-15.0 -fobjc-arc -fblocks -fsyntax-only -Wall -Wextra -Werror \
  -Wno-unused-variable -Wno-undefined-internal -Wno-objc-root-class -Wno-incomplete-implementation -Wno-nullability-completeness \
  -isystem "$here/stub-sdk" -I"$here/stub-sdk" -I"$src/pkg/ui/mac" -I"$src/pkg/ui" "$tmp/check.m"
echo "system_mac.inc, a held press: type-check against the stubs"
mkdir -p "$tmp/fw/Cocoa" "$tmp/fw/Metal" "$tmp/fw/QuartzCore" "$tmp/fw/Foundation" "$tmp/fw/objc" "$tmp/fw/mach"
for h in Cocoa/Cocoa.h Metal/Metal.h QuartzCore/QuartzCore.h Foundation/Foundation.h objc/runtime.h mach/mach.h mach/mach_vm.h; do echo '#include "MetalStub.h"' > "$tmp/fw/$h"; done
${CC:-clang} -std=gnu2x -fobjc-runtime=macosx-15.0 -fobjc-arc -fblocks -fsyntax-only -Wall -Werror -Wno-objc-root-class -Wno-incomplete-implementation \
  -Wno-nullability-completeness -Wno-unknown-attributes -I"$tmp/fw" -isystem "$here/stub-sdk" "$here/parts.m"
echo "parts.m, gputrace.h: type-check against the stubs"
# probe.m uses more of Apple's than the stubs have, so its types are not judged here. Its braces are.
if ${CC:-clang} -std=gnu2x -fobjc-runtime=macosx-15.0 -fobjc-arc -fblocks -fsyntax-only -ferror-limit=0 -w -I"$tmp/fw" -isystem "$here/stub-sdk" \
  "$here/probe.m" 2>&1 | grep -E "extraneous closing|expected identifier or|expected '[]});]|expected ';'"; then echo "probe.m: does not parse"; exit 1; fi
echo "probe.m: parses"
