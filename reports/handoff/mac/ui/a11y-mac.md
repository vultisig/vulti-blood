# The toolkit's accessibility part on a Mac (queue entry 11, parts 1 and 2)

2026-12-27, 02:03 to 02:12 +04, the Mac session. Apple M5 Max, macOS 26.6 (25G72), Xcode 27.2, Apple clang 21.0.0, Swift
6.4.2. Toolkit: vultisig/blood `vulti/ui-all` at `be6544f2`, not changed. vulti-blood main at `28499ba3`, nothing of it
mended. Blood: upstream v0.0.23 built from source here (`#219fa5d2`). Nobody at the keyboard, Accessibility already allowed.
By the task's notes a keychain password window and a question about access to other apps' data were on screen; neither was
touched. NOT pushed.

## Outcome

- **No compile error anywhere:** clang prints nothing, the tests pass 75 of 75, and `ax.swift` compiles as written.
- **`run.sh`, twice, the same lines: 22 `yes`, 2 `NO`.** Both have one cause, a fault in the toolkit's `a11y_mac.m`:
  **no Blood element tells macOS which actions it has.** Every element answers the question for its action names with error
  -25200. A named action that is sent anyway does arrive.
- **With a mend in a scratch copy: 24 `yes`, 0 `NO`, twice**, and the tree is what Linux said, line for line.
- **The serious line is `yes`:** no attribute of any element holds the secret.

| | Picked | Passed |
|---|---:|---:|
| `mac_smoke_tests` | 9 | 9 |
| `mac_shell_tests` | 28 | 28 |
| `mac_a11y_tests`, `a11y_reach_tests`, `ime_compose_tests` | 38 | 38 |
| `run.sh` as written, run 1 and run 2 | 24 | 22 and 22 |
| the same steps with the mend, run 1 and run 2 | 24 | 24 and 24 |
| `mac_smoke_tests` and `mac_a11y_tests` with the mend | 11 | 11 |

The tests do not catch the fault: they pass with it and without it.

## The two failing lines

```
NO : the tree differs, above
NO : it offers AXScrollToVisible
```

The tree differs only by the missing `AXPress`, `AXIncrement`, `AXDecrement` and `AXShowMenu`, on 14 lines (whole diff in
`a11y-mac/run-1.txt`). Without the mend "the slider offers no press" is `yes` for the wrong reason: nothing is offered.
With the mend it is `yes` with the slider's own two actions listed.

**The cause.** `accessibilityActionNames` in `a11y_mac.m` calls `[super accessibilityActionNames]`, and
`accessibilityPerformAction:` calls super too. `NSAccessibilityElement` does not have these methods; `NSView` has. A small
program (`a11y-mac/sup.m`) shows it for the first; for the second it is read from the code and fits the error below:

```
element responds to accessibilityActionNames: 0, view: 1, NSObject: 0
exception: NSInvalidArgumentException: -[E accessibilityActionNames]: unrecognized selector sent to instance ...
```

From outside (`a11y-mac/names.m`, whole output in `names-as-written.txt`) the window and its three title bar buttons answer
with error 0, and each Blood element with -25200. The program does not end.

**The mend** (`a11y-mac/a11y_mac.diff`), made in a scratch copy only:

```diff
 - (NSArray<NSAccessibilityActionName> *)accessibilityActionNames {
-    NSArray<NSAccessibilityActionName> *names = [super accessibilityActionNames] ?: @[];
-    return [names containsObject:kScrollToVisible] ? names : [names arrayByAddingObject:kScrollToVisible];
+    // NSAccessibilityElement does not implement the older interface: no call to super here.
+    NSMutableArray<NSAccessibilityActionName> *names = [NSMutableArray array];
+    if ([self isAccessibilitySelectorAllowed:@selector(accessibilityPerformPress)]) [names addObject:NSAccessibilityPressAction];
+    if ([self isAccessibilitySelectorAllowed:@selector(accessibilityPerformIncrement)]) [names addObject:NSAccessibilityIncrementAction];
+    if ([self isAccessibilitySelectorAllowed:@selector(accessibilityPerformDecrement)]) [names addObject:NSAccessibilityDecrementAction];
+    if ([self isAccessibilitySelectorAllowed:@selector(accessibilityPerformShowMenu)]) [names addObject:NSAccessibilityShowMenuAction];
+    [names addObject:kScrollToVisible];
+    return names;
 }
@@
     if ([action isEqualToString:kScrollToVisible]) [self scrollToVisible];
-    else [super accessibilityPerformAction:action];
+    else if ([action isEqualToString:NSAccessibilityPressAction]) [self accessibilityPerformPress];
+    else if ([action isEqualToString:NSAccessibilityIncrementAction]) [self accessibilityPerformIncrement];
+    else if ([action isEqualToString:NSAccessibilityDecrementAction]) [self accessibilityPerformDecrement];
+    else if ([action isEqualToString:NSAccessibilityShowMenuAction]) [self accessibilityPerformShowMenu];
```

With it an action the element does not have (`AXConfirm`, `AXPick` on the slider) is answered with success and does
nothing; as written the answer is error -25200. The program lives in both cases.

## The two questions

**Does VoiceOver's scroll request arrive?** The request does; whether VoiceOver sends it needs a person. `AXScrollToVisible`
sent through the accessibility interface is taken, row 4,001 comes into the window under the same element, and twenty rows
from top to bottom are each reached, in all four runs. But as written no element *offers* the action, so VoiceOver has
nothing that tells it to send it. With the mend each element offers it.

**Is there a system text-size setting to read?** None was found, and it cannot be settled without a person moving the
setting. Read here with nothing changed (`a11y-mac/ts.swift`): `NSFont.preferredFont(.body)` 13.0, `systemFontSize` 13.0,
SwiftUI's `dynamicTypeSize` "large", key `FontSizeCategory` of `com.apple.universalaccess` not there. In the headers of
AppKit, Accessibility, ApplicationServices, CoreText and Foundation (SDK 27.2) a search for ContentSizeCategory, TextSize,
FontSizeCategory and DynamicType finds one line, an option for reading HTML.

## Numbers

- 5,000 rows, asked for twice: 8 ms in each run.
- Footprint of the test window at the end of `run.sh`: 232 MB, both runs.
- The secret, asked for by range as well (`a11y-mac/unk.m`): the secure field refuses `AXStringForRange` and `AXAttributedStringForRange` (error -25213).

## Not run

Part 3 (real input methods), part 4 (moving the text size), part 5 (a person). The tests at `0236ff9a`: nothing failed to
compare.

## Needs the owner

- Part 3: the three `ax ... ime` commands, which send keys to what is in front.
- Part 4: Text size moved once, with `ts.swift` run before and after.
- Part 5, best after the mend: without it VoiceOver is told of no action on any control.

## Files in `a11y-mac/`

`run-1.txt`, `run-2.txt` (whole output as written), `mended-1.txt`, `mended-2.txt`, `a11y_mac.diff`,
`compiler-and-tests.txt`, `names-as-written.txt`, `names-mended.txt`, and the small programs `names.m`, `sup.m`, `unk.m`,
`ts.swift`. Local paths are replaced.
