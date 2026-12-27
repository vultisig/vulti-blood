// Lists the input sources that are switched on, and the current one. Changes nothing.
import Carbon
func id(_ s: TISInputSource) -> String { Unmanaged<CFString>.fromOpaque(TISGetInputSourceProperty(s, kTISPropertyInputSourceID)!).takeUnretainedValue() as String }
print("current: \(id(TISCopyCurrentKeyboardInputSource().takeRetainedValue()))")
for s in TISCreateInputSourceList(nil, false).takeRetainedValue() as! [TISInputSource] { print("on: \(id(s))") }
