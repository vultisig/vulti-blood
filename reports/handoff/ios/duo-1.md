# Blood iOS: the iPhone Duo, closed, open, half open (the owner's "don't forget iphone duo compatibility")

2026-12-27. The iPhone Duo simulator of this Mac (iOS 27.2), the app as `sim-1.md` built it (toolkit `1137f818`,
red look), on its first screen. The hinge moved by the simulator tool while the app ran; one launch, no restart.
Four pictures in `duo-1/`, taken by me.

| Pose | Lit screen (points) | What is seen |
|---|---|---|
| closed (as found) | 905 by 1316, outer | the app fills the screen and keeps out of the status column on the right |
| open | 1314 by 924, inner | laid out anew at once for the wide screen: no black bars, nothing cut, one centred column |
| half open (130 degrees) | 1314 by 924, inner | the same as open |
| closed again | 905 by 1316, outer | the same as the first picture |

The hinge was put back as found (closed) and the simulator shut down.

Read, as Apple's resizability checks ask: a launch screen is declared; `UIRequiresFullScreen` is not set; the
scene life cycle is used; no `UIScreen.main`, interface orientation or idiom is asked anywhere in the host or the
shell; the scale is the view's own trait (`1137f818`); insets are read from the view and followed when they change.
`main.m` answers portrait only for `supportedInterfaceOrientations`, as the released app.

Wrong, small: the home screen's grid lines stop at the status column instead of running under it; "software key"
sits at the very top edge on both screens.

Not seen: any screen but the first one in the three poses (the list, a login, a sheet, the keyboard up while the
phone opens); a fold while typing; the hinge's line through the content when half open; dark. No wide layout is
made for the inner screen, as decision 41 says: the one column is centred.
