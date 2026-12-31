#!/bin/sh
# text-size.sh FOLDER      the system's text size on the iPhone (text-size.patch). FOLDER: made by ios/ui_shell/workspace.sh. No Mac, no device.
# The view's own arithmetic runs here as it stands. Then every number that goes between the view and the app is looked at: none may miss the scale.
# That the view and main.m are right by type is check.sh's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ws=$(cd "${1:?folder made by ios/ui_shell/workspace.sh}" && pwd); view=$ws/pkg/ui/ios/BloodView.m
d=$(mktemp -d "${TMPDIR:-/tmp}/ios-text.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
{
    cat <<'C'
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdbool.h>
typedef double CGFloat; typedef struct { double width, height; } CGSize;
static CGSize CGSizeMake(double w, double h) { return (CGSize){ w, h }; }
#define MIN(a, b) ((a) < (b) ? (a) : (b))
#define MAX(a, b) ((a) > (b) ? (a) : (b))
C
    sed -n '/^typedef struct { CGFloat scale; CGSize size; } Points;/,/^}/p' "$view"
    cat <<'C'
static int bad;
#define IS(x) do { if (!(x)) { printf("no: %s (line %d)\n", #x, __LINE__); bad++; } } while (0)
int main(void) {
    // At 100 % the window is the view.
    Points one = points_of(CGSizeMake(390, 844), 17);
    IS(one.scale == 1 && one.size.width == 390 && one.size.height == 844);
    // iOS has its body text at 14 to 23, and with the accessibility sizes to 53.
    const double text[] = { 14, 15, 16, 19, 21, 23, 28, 33, 40, 47, 53 }, wide[] = { 320, 375, 390, 393, 402, 430, 440 };
    for (int i = 0; i < 11; i++) for (int k = 0; k < 7; k++) for (double high = 568; high <= 956; high += 97) {
        Points p = points_of(CGSizeMake(wide[k], high), text[i]);
        IS(p.size.width == floor(p.size.width) && p.size.height == floor(p.size.height) && p.size.width >= 195);
        // As wide as the view, and no more than a point of its own higher.
        IS(fabs(p.size.width * p.scale - wide[k]) < 1e-9 && p.size.height * p.scale >= high - 1e-9 && p.size.height * p.scale < high + p.scale);
        // As much as the text, to half a point of the width, or as much as 195 allow.
        double asked = MIN(text[i] / 17, wide[k] / 195);
        IS(fabs(p.scale / asked - 1) < 0.5 / 195 + 1e-9);
    }
    IS(points_of(CGSizeMake(390, 844), 53).scale == 2);
    // A window that is narrower by itself is never enlarged, and a size that is none is 100 %.
    IS(points_of(CGSizeMake(180, 400), 53).scale == 1);
    IS(points_of(CGSizeMake(390, 844), 0).scale == 1 && points_of(CGSizeMake(390, 844), NAN).scale == 1);
    if (!bad) puts("text-size: the window in points: well");
    return bad != 0;
}
C
} > "$d/points.c"
${CC:-cc} -Wall -Werror -o "$d/points" "$d/points.c" -lm
"$d/points"
python3 - "$view" "$here/../main.m" <<'P'
import re, sys
view, main = (open(p).read() for p in sys.argv[1:])
bad = []
def need(ok, what):
    if not ok: bad.append(what)
# All that the app hears in points goes through `fixed`, and each of those has the scale.
for n, line in enumerate(view.split("\n"), 1):
    for got in re.findall(r"\bfixed\(([^()]*(?:\([^()]*\)[^()]*)*)\)", line.split("//")[0]):
        if got == "CGFloat x": continue
        need(re.search(r"/ (by|_points\.scale)$", got) or re.match(r"(_points\.size|app)\.(width|height)$", got), f"BloodView.m {n}: fixed({got}) without the scale")
# All that it says in points is shown through `shown:`.
for part in ("x", "y", "w", "h"):
    for who in ("node", "c"):
        for m in re.finditer(rf"\b{who}->{part}\b", view): need("[self shown:" in view[view.rfind("\n", 0, m.start()):m.start()], f"{who}->{part} without shown:")
need("UITraitPreferredContentSizeCategory" in view, "a change of the setting is not heard")
need("_points.scale == points.scale" in view, "a change of the setting alone lays nothing out")
need(view.index("[self letGo];\n    if (_points.scale") < view.index("_points = points;"), "a finger is let go with the new scale")
need(main.count("locationInView:_blood]") == 2 and main.count("_blood.pointScale") == 2 and "(float)p.x" not in main, "main.m gives the app a place in the view's points")
if bad: sys.exit("\n".join("text-size: " + b for b in bad))
print("text-size: every place that is said between the view and the app has the scale")
P
