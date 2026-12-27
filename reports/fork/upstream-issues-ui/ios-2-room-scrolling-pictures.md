<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. Written on branch vulti/ui-ios; not yet compiled with Apple's compiler. -->
**Title:** ui.ios: insets for the app, momentum, back, pictures and 120 Hz

**Problem**
An app on `BloodViewController` cannot draw under the status bar or behind the keyboard; a list stops the moment the finger lifts; there is no way back from the left edge; `blood_ui_image`, `blood_ui_field_offsets` and the clipboard's functions have no body on iOS, so an app that uses one does not link; the display link asks for no rate, so iOS gives 60 Hz.

**Proposed behavior**
As Android has it: the surface fills the screen and the app hears how much the system covers, at every frame of the keyboard's movement (`EV_EDGES`). Scrolling comes from a `UIScrollView` that nobody sees, so slop, momentum and stopping are UIKit's. A `UIScreenEdgePanGestureRecognizer` sends Escape while `REQ_BACK` is set. The missing functions call the renderer that is there. The link asks for 80 to 120 Hz.

**Alternatives**
Momentum computed in Blood: it would have to follow each version of iOS.
