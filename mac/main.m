// Thachlio Type cho macOS: bộ gõ tiếng Việt dùng InputMethodKit. Không mở kết nối mạng, không ghi lại chữ gõ.
#import <Cocoa/Cocoa.h>
#import <InputMethodKit/InputMethodKit.h>
#import "BoGo.h"

static NSString *const KHOA[] = {@"dauMoi", @"chinhTa", @"khoiPhuc", @"tuDo", @"wLaU", @"ngoacVuong"};
static NSString *const NHAN[] = {@"Đặt dấu kiểu mới (hoà, thuý)", @"Kiểm tra chính tả", @"Trả lại phím khi không phải tiếng Việt",
                                 @"Bỏ dấu ở cuối tiếng", @"Phím w đứng riêng thành ư", @"Phím [ ] thành ơ ư"};
static BOOL gTiengViet = YES;

static NSString *TepGoTat(void) {
    NSString *d = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"ThachKey"];
    [NSFileManager.defaultManager createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil];
    return [d stringByAppendingPathComponent:@"go-tat.txt"];
}

@interface ThachKeyController : IMKInputController <ManHinh>
@end

@implementation ThachKeyController {
    BoGo *_bo;
    id _client;
    BOOL _choDoi;
}

- (instancetype)initWithServer:(IMKServer *)server delegate:(id)delegate client:(id)client {
    if ((self = [super initWithServer:server delegate:delegate client:client])) {
        [NSUserDefaults.standardUserDefaults registerDefaults:@{@"kieu": @0, @"chinhTa": @YES, @"khoiPhuc": @YES, @"tuDo": @YES, @"wLaU": @YES}];
        _bo = [BoGo new];
        _bo.man = self;
        _client = client;
        [self napCauHinh];
    }
    return self;
}

- (void)napCauHinh {
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults;
    tk_tuy_chon tc;
    tk_mac_dinh(&tc);
    tc.kieu = (int)[u integerForKey:@"kieu"];
    int *o[] = {&tc.dau_moi, &tc.chinh_ta, &tc.khoi_phuc, &tc.tu_do, &tc.w_la_u, &tc.ngoac_vuong};
    for (int i = 0; i < 6; i++) *o[i] = [u boolForKey:KHOA[i]];
    NSString *tat = [NSString stringWithContentsOfFile:TepGoTat() encoding:NSUTF8StringEncoding error:nil] ?: @"";
    tc.go_tat = tat.length > 0;
    [_bo datTuyChon:&tc goTat:tat];
    _bo.tiengViet = gTiengViet;
}

- (void)dangGo:(NSString *)s {
    NSDictionary *a = @{NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle)};
    [_client setMarkedText:[[NSAttributedString alloc] initWithString:s attributes:a]
            selectionRange:NSMakeRange(s.length, 0) replacementRange:NSMakeRange(NSNotFound, NSNotFound)];
}

- (void)gui:(NSString *)s { [_client insertText:s replacementRange:NSMakeRange(NSNotFound, NSNotFound)]; }

- (NSUInteger)recognizedEvents:(id)sender { return NSEventMaskKeyDown | NSEventMaskFlagsChanged; }

- (BOOL)handleEvent:(NSEvent *)e client:(id)sender {
    _client = sender;
    NSEventModifierFlags m = e.modifierFlags & (NSEventModifierFlagShift | NSEventModifierFlagControl | NSEventModifierFlagOption | NSEventModifierFlagCommand);
    if (e.type == NSEventTypeFlagsChanged) {          // Ctrl + Shift: đổi Việt/Anh
        if (m == (NSEventModifierFlagControl | NSEventModifierFlagShift)) _choDoi = YES;
        else if (_choDoi && m == 0) { _choDoi = NO; [_bo chot]; gTiengViet = !gTiengViet; _bo.tiengViet = gTiengViet; }
        return NO;
    }
    if (e.type != NSEventTypeKeyDown) return NO;
    _choDoi = NO;
    if (m & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption)) { [_bo chot]; return NO; }
    _bo.tiengViet = gTiengViet;
    switch (e.keyCode) {
        case 51: return [_bo xoa];                    // Xoá lùi
        case 53: return [_bo daoTu];                  // Esc: trả lại phím đã bấm
        case 36: case 76: case 48: case 117:          // Enter, Tab, Delete
        case 123: case 124: case 125: case 126: case 115: case 119: case 116: case 121:
            [_bo chot];
            return NO;
    }
    NSString *s = e.characters;
    if (s.length != 1) { [_bo chot]; return NO; }
    return [_bo phim:[s characterAtIndex:0]];
}

- (void)commitComposition:(id)sender { [_bo chot]; }
- (void)activateServer:(id)sender { _client = sender; [_bo huy]; [self napCauHinh]; }
- (void)deactivateServer:(id)sender { [_bo chot]; }

- (NSMenuItem *)muc:(NSString *)nhan action:(SEL)a tag:(NSInteger)tag bat:(BOOL)bat {
    NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:nhan action:a keyEquivalent:@""];
    i.target = self;
    i.tag = tag;
    i.state = bat ? NSControlStateValueOn : NSControlStateValueOff;
    return i;
}

- (NSMenu *)menu {
    NSUserDefaults *u = NSUserDefaults.standardUserDefaults;
    BOOL en = [u boolForKey:@"ui_english"];
    NSString *const labelsEN[] = {@"Modern tone placement (hoà, thuý)", @"Check spelling",
        @"Restore non-Vietnamese keystrokes", @"Allow tones at the end of a syllable",
        @"Standalone w produces ư", @"Use [ and ] for ơ and ư"};
    NSMenu *m = [[NSMenu alloc] initWithTitle:@"Thachlio Type"];
    [m addItem:[self muc:(en ? @"Vietnamese input (Ctrl + Shift)" : @"Gõ tiếng Việt (Ctrl + Shift)") action:@selector(chonViet:) tag:0 bat:gTiengViet]];
    NSString *kieu[] = {@"Telex", @"VNI", @"VIQR"};
    for (int i = 0; i < 3; i++) [m addItem:[self muc:kieu[i] action:@selector(chonKieu:) tag:i bat:[u integerForKey:@"kieu"] == i]];
    [m addItem:NSMenuItem.separatorItem];
    for (int i = 0; i < 6; i++) [m addItem:[self muc:(en ? labelsEN[i] : NHAN[i]) action:@selector(chonMuc:) tag:i bat:[u boolForKey:KHOA[i]]]];
    [m addItem:NSMenuItem.separatorItem];
    [m addItem:[self muc:(en ? @"Open shortcuts file…" : @"Mở tệp gõ tắt…") action:@selector(moGoTat:) tag:0 bat:NO]];
    [m addItem:NSMenuItem.separatorItem];
    [m addItem:[self muc:@"Giao diện · Tiếng Việt" action:@selector(chonNgonNgu:) tag:0 bat:!en]];
    [m addItem:[self muc:@"Interface · English" action:@selector(chonNgonNgu:) tag:1 bat:en]];
    return m;
}

// Mục trong thực đơn bộ gõ: InputMethodKit đưa NSMenuItem trong từ điển thông tin.
static NSMenuItem *Muc(id s) { return [s isKindOfClass:NSDictionary.class] ? s[kIMKCommandMenuItemName] : s; }

- (void)chonNgonNgu:(id)s {
    NSMenuItem *item = Muc(s);
    if (!item || (item.tag != 0 && item.tag != 1)) return;
    [NSUserDefaults.standardUserDefaults setBool:(item.tag == 1) forKey:@"ui_english"];
}

- (void)chonViet:(id)s { [_bo chot]; gTiengViet = !gTiengViet; _bo.tiengViet = gTiengViet; }
- (void)chonKieu:(id)s { [_bo chot]; [NSUserDefaults.standardUserDefaults setInteger:Muc(s).tag forKey:@"kieu"]; [self napCauHinh]; }
- (void)chonMuc:(id)s {
    [_bo chot];
    NSString *k = KHOA[Muc(s).tag];
    [NSUserDefaults.standardUserDefaults setBool:![NSUserDefaults.standardUserDefaults boolForKey:k] forKey:k];
    [self napCauHinh];
}
- (void)moGoTat:(id)s {
    NSString *t = TepGoTat();
    if (![NSFileManager.defaultManager fileExistsAtPath:t])
        [@"# Mỗi dòng: viết tắt=nội dung đầy đủ\n" writeToFile:t atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [NSWorkspace.sharedWorkspace openURL:[NSURL fileURLWithPath:t]];
}
@end

static IMKServer *gServer;

int main(void) {
    @autoreleasepool {
        gServer = [[IMKServer alloc] initWithName:@"ThachKey_Connection" bundleIdentifier:NSBundle.mainBundle.bundleIdentifier];
        if (!gServer) return 1;
        [[NSApplication sharedApplication] run];
    }
    return 0;
}
