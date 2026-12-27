// What Blood says is on an extension's panel, shown with iOS's own controls. It decides nothing. Of both extensions: AutoFill.m and Share.m.
#pragma once
#import <UIKit/UIKit.h>
#include "vulti_fill.h"

// app.fill's: what a part sends, and what there is to do after a call.
enum { FillType = 1, FillSearch = 2, FillCancel = 8, FillChange = 24, FillCopy = 25 };
enum { FillEnded = 1, FillWork = 2, FillWaits = 4, FillTicks = 16 };

/// One of the two families of calls: AutoFill's flow (`vulti_fill_*`), or a sheet (`vulti_sheet_*`).
typedef struct {
    int64_t (*tell)(uint64_t h, int32_t what, uint64_t i, const uint8_t *text, size_t n);
    int64_t (*panel)(uint64_t h, uint8_t *out, size_t room);
    uint64_t (*work)(uint64_t h);
    uint64_t (*run)(uint64_t work);
    int64_t (*land)(uint64_t h, uint64_t got);
    int64_t (*forget)(uint64_t n);
    int64_t (*close)(uint64_t h);
} VultiCalls;
extern const VultiCalls VultiFlowCalls, VultiSheetCalls;

@interface VultiPanel : UITableViewController <UITextFieldDelegate>
/// `h` 0: it could not be opened, and `ended` is called with NO at once when it comes on screen.
- (instancetype)initWithCalls:(const VultiCalls *)calls handle:(uint64_t)h ended:(void (^)(uint64_t h, BOOL whole))ended;
@end

const uint8_t *VultiBytes(NSData *d);
NSData *VultiUTF8(NSString *s);
/// The app group's folder, the person's language of the app's eleven, and its table.
NSData *VultiFolder(void);
NSData *VultiLanguage(void);
NSData *VultiWords(NSData *language);
/// `panel` in a bar of its own, filling `in`.
void VultiShow(VultiPanel *panel, UIViewController *in);
