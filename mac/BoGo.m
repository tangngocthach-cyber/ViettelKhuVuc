#import "BoGo.h"

@implementation BoGo {
    tk_may _may;
    tk_ra _ra;
    NSMutableString *_chu;
}

- (instancetype)init {
    if ((self = [super init])) {
        _chu = [NSMutableString string];
        _tiengViet = YES;
        tk_tuy_chon tc;
        tk_mac_dinh(&tc);
        tk_khoi_tao(&_may, &tc);
    }
    return self;
}

- (void)datTuyChon:(const tk_tuy_chon *)tc goTat:(NSString *)vanBan {
    tk_tuy_chon t = *tc;
    tk_tat_xoa_het();
    for (NSString *d in [vanBan componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
        NSRange r = [d rangeOfString:@"="];
        if (r.location == NSNotFound || r.location == 0 || [d hasPrefix:@"#"]) continue;
        NSString *a = [[d substringToIndex:r.location] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        NSString *b = [d substringFromIndex:r.location + 1];
        if (a.length && b.length) tk_tat_them(a.UTF8String, b.UTF8String);
    }
    tk_khoi_tao(&_may, &t);
}

- (BOOL)dangCoChu { return _chu.length > 0; }

- (BOOL)ap {
    if (!_ra.nuot) return NO;
    NSUInteger xoa = MIN((NSUInteger)MAX(_ra.xoa, 0), _chu.length);
    [_chu deleteCharactersInRange:NSMakeRange(_chu.length - xoa, xoa)];
    for (int i = 0; i < _ra.n; i++) {
        unichar u = (unichar)_ra.chu[i];   // chữ Việt đều nằm trong mặt phẳng cơ bản
        [_chu appendString:[NSString stringWithCharacters:&u length:1]];
    }
    return YES;
}

- (void)guiHet {
    if (!_chu.length) return;
    NSString *s = [_chu copy];
    [_chu setString:@""];
    [self.man gui:s];
}

- (BOOL)phim:(uint32_t)c {
    if (!_tiengViet) return NO;
    if (c < 32 || c == 127 || c > 0xFFFF || (c >= 0xF700 && c <= 0xF8FF)) { [self chot]; return NO; }
    tk_phim(&_may, c, &_ra);
    if (![self ap]) {
        unichar u = (unichar)c;
        [_chu appendString:[NSString stringWithCharacters:&u length:1]];
    }
    if (_may.t.n > 0) [self.man dangGo:[_chu copy]]; else [self guiHet];
    return YES;
}

- (BOOL)xoa {
    if (!_chu.length) { tk_dat_lai(&_may); return NO; }
    tk_xoa_lui(&_may, &_ra);
    if (![self ap]) [_chu deleteCharactersInRange:NSMakeRange(_chu.length - 1, 1)];
    [self.man dangGo:[_chu copy]];
    return YES;
}

- (BOOL)daoTu {
    if (!_chu.length) return NO;
    tk_dao_tu(&_may, &_ra);
    if ([self ap]) [self.man dangGo:[_chu copy]];
    return YES;
}

- (void)chot {
    if (_chu.length) { tk_chot(&_may, &_ra); [self ap]; }
    [self guiHet];
    tk_dat_lai(&_may);
}

- (void)huy { [_chu setString:@""]; tk_dat_lai(&_may); }
@end
