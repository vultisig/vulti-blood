#!/bin/sh
# Inspect the emitted LLVM directory for a phone target containing the
# Blood sheets and image worker. No Apple SDK or input images needed.
set -eu
dir=${1:?directory containing Blood LLVM shards}
set -- "$dir"/*.ll
test -f "$1" || { echo "No LLVM shards in $dir" >&2; exit 1; }
classes=$(LC_ALL=C grep -hoE 'OBJC_CLASS_\$_[A-Za-z0-9_]+' "$@" | cut -c14- | sort -u)
for required in UIImagePickerController UIImage NSItemProvider PHPickerViewController PHPickerConfiguration PHPickerFilter UIDocumentPickerViewController NSFileAccessIntent VNRecognizeTextRequest PDFDocument QLPreviewController CALayer UIColor; do
    echo "$classes" | grep -qx "$required" || { echo "Missing $required" >&2; exit 1; }
done
if echo "$classes" | grep -Ex 'NS(Application|RunningApplication|Image|OpenPanel|SavePanel|SharingServicePicker|Window|Workspace)|QLPreviewPanel|SFSafariExtensionManager'; then
    echo 'Desktop class reached by phone code' >&2
    exit 1
fi
grep -qh '^define .*@ui_shell_picked(' "$@" || { echo 'Missing Photos delegate' >&2; exit 1; }
echo 'Photos delegate, picker, Vision and PDF present. Desktop classes absent.'
for needle in "imagePickerControllerDidCancel:" "imagePickerController:didFinishPickingMediaWithInfo:" "isSourceTypeAvailable:" "setSourceType:" "initWithObject:" "UIImagePickerControllerOriginalImage" "documentPicker:didPickDocumentsAtURLs:" "documentPickerWasCancelled:" "coordinateAccessWithIntents:queue:byAccessor:" 'numberOfPreviewItemsInPreviewController:' 'previewController:previewItemAtIndex:' 'UIActivityViewController' 'setCompletionWithItemsHandler:'; do
    grep -Fqh "$needle" "$@" || { echo "Missing $needle" >&2; exit 1; }
done
echo 'Quick Look data source and share sheet present.'
for required in NSURLSession NSURLSessionConfiguration UNUserNotificationCenter UNCalendarNotificationTrigger UNMutableNotificationContent UNNotificationRequest AVCaptureDevice AVCaptureSession AVCaptureVideoDataOutput AVCaptureVideoPreviewLayer VNDetectBarcodesRequest CATransaction; do
    echo "$classes" | grep -qx "$required" || { echo "Missing $required" >&2; exit 1; }
done
if echo "$classes" | grep -qx 'NSView'; then
    echo 'Desktop preview reached by phone code' >&2
    exit 1
fi
for root in vulti_ios_download ui_shell_fetch_data ui_shell_fetch_done ui_shell_fetch_moved ui_shell_fetch_over ui_shell_frame ui_shell_nothing vulti_ios_scan_start vulti_ios_scan_stop; do
    grep -qh "^define .*@${root}(" "$@" || { echo "Missing $root" >&2; exit 1; }
done
for needle in 'setMask:' 'setOpacity:' 'blackColor' 'CGColor' 'setBackgroundColor:' 'bookmarkDataWithOptions:includingResourceValuesForKeys:relativeToURL:error:' 'URLByResolvingBookmarkData:options:relativeToURL:bookmarkDataIsStale:error:' 'coordinateWritingItemAtURL:options:error:byAccessor:' 'writeToURL:options:error:' 'initForExportingURLs:asCopy:' 'addSublayer:' 'removeFromSuperlayer' 'captureOutput:didOutputSampleBuffer:fromConnection:'; do
    grep -Fqh "$needle" "$@" || { echo "Missing $needle" >&2; exit 1; }
done
echo 'Export, capture callbacks, Vision scanner, iOS preview, downloads and local reminders present.'
