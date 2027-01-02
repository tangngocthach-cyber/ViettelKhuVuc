// Giữ chữ đang gõ dở và quyết định lúc nào gửi cho ứng dụng. Không phụ thuộc InputMethodKit để thử được.
#import <Foundation/Foundation.h>
#include "thachkey.h"

@protocol ManHinh
- (void)dangGo:(NSString *)s;   // chữ đang gõ (gạch chân)
- (void)gui:(NSString *)s;      // chốt
@end

@interface BoGo : NSObject
@property(nonatomic) BOOL tiengViet;
@property(nonatomic, weak) id<ManHinh> man;
- (void)datTuyChon:(const tk_tuy_chon *)tc goTat:(NSString *)vanBan;
- (BOOL)phim:(uint32_t)c;       // YES: đã nhận phím
- (BOOL)xoa;
- (BOOL)daoTu;
- (void)chot;
- (void)huy;
@property(nonatomic, readonly) BOOL dangCoChu;
@end
