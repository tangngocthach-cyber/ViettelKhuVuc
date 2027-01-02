// Thử BoGo với lõi thật trên máy Mac.
#import "BoGo.h"
@interface Gia : NSObject <ManHinh> @property NSMutableString *chot; @property NSString *go; @end
@implementation Gia
- (void)dangGo:(NSString *)s { self.go = s; }
- (void)gui:(NSString *)s { [self.chot appendString:s]; self.go = @""; }
@end
static int so, hong;
static void kt(BoGo *b, Gia *g, NSString *ten, NSString *phim, NSString *mong) {
    [b huy]; g.chot = [NSMutableString string]; g.go = @"";
    for (NSUInteger i = 0; i < phim.length; i++) {
        unichar c = [phim characterAtIndex:i];
        if (c == '\b') { if (![b xoa] && g.chot.length) [g.chot deleteCharactersInRange:NSMakeRange(g.chot.length - 1, 1)]; }
        else if (c == 27) [b daoTu];
        else if (![b phim:c]) [g.chot appendFormat:@"%C", c];
    }
    NSString *co = [g.chot stringByAppendingString:g.go]; so++;
    BOOL dung = [co isEqualToString:mong]; if (!dung) hong++;
    printf("%s %s [%s]\n", dung ? "OK  " : "HONG", ten.UTF8String, [co stringByReplacingOccurrencesOfString:@"\n" withString:@"\\n"].UTF8String);
}
int main(void) {
    @autoreleasepool {
        BoGo *b = [BoGo new]; Gia *g = [Gia new]; b.man = g;
        tk_tuy_chon tc; tk_mac_dinh(&tc); tc.go_tat = 1; [b datTuyChon:&tc goTat:@"vn=Việt Nam\n"];
        kt(b, g, @"Telex mot cau", @"Vieetj Nam ddaatj giair quoocs tees. ", @"Việt Nam đật giải quốc tế. ");
        kt(b, g, @"Enter", @"xin chaof\n", @"xin chào\n");
        kt(b, g, @"Xoa khi dang go", @"toans\b", @"toá");
        kt(b, g, @"Xoa sau dau cach", @"a \b", @"a");
        kt(b, g, @"Tu tieng Anh", @"window text ", @"window text ");
        kt(b, g, @"Go tat", @"vn ", @"Việt Nam ");
        kt(b, g, @"Dao ve phim da bam", @"as\x1b ", @"as ");
        b.tiengViet = NO; kt(b, g, @"Tieng Anh", @"Vieetj ", @"Vieetj "); b.tiengViet = YES;
        tk_mac_dinh(&tc); tc.kieu = TK_VNI; [b datTuyChon:&tc goTat:@""];
        kt(b, g, @"VNI", @"Vie65t Nam ", @"Việt Nam ");
        printf("%d phep thu, %d hong\n", so, hong);
    }
    return hong ? 1 : 0;
}
