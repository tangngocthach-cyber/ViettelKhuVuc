// Kiểm tra macOS có nhận Thạch Key là một nguồn nhập hay không.
#import <Carbon/Carbon.h>
#import <Foundation/Foundation.h>
int main(int argc, char **argv) {
    @autoreleasepool {
        NSURL *u = [NSURL fileURLWithPath:@(argv[1])];
        printf("TISRegisterInputSource: %d\n", (int)TISRegisterInputSource((__bridge CFURLRef)u));
        sleep(3);
        NSDictionary *f = @{(__bridge NSString *)kTISPropertyBundleID: @"vn.thach.inputmethod.ThachKey"};
        NSArray *a = CFBridgingRelease(TISCreateInputSourceList((__bridge CFDictionaryRef)f, true));
        printf("So nguon nhap Thach Key macOS nhan ra: %lu\n", (unsigned long)a.count);
    }
    return 0;
}
