/* Thạch Key - lõi gõ tiếng Việt. Viết mới, không dùng mã của bộ gõ khác.
 * Không cấp phát động, không phụ thuộc thư viện C: dùng chung cho Windows,
 * Linux, macOS, Android và bản web (WebAssembly). */
#ifndef THACHKEY_H
#define THACHKEY_H
#include <stdint.h>

#define TK_TELEX 0
#define TK_VNI   1
#define TK_VIQR  2

#define TK_UNICODE     0   /* dựng sẵn */
#define TK_UNICODE_TH  1   /* tổ hợp: dấu thanh là ký tự ghép */
#define TK_TCVN3       2   /* ABC, phông .Vn* */
#define TK_VNI_WIN     3   /* phông VNI-* */
#define TK_VIQR_MA     4   /* chỉ dùng khi chuyển mã */
#define TK_KHONG_DAU   5   /* chỉ dùng khi chuyển mã */

#define TK_MAX_TU   32     /* số chữ tối đa của một tiếng đang gõ */
#define TK_MAX_RA   1024   /* đủ cho một mục gõ tắt dài */

typedef struct {
    int kieu;        /* TK_TELEX / TK_VNI / TK_VIQR */
    int bang_ma;     /* TK_UNICODE / TK_UNICODE_TH */
    int dau_moi;     /* 1: hoà, thuý   0: hòa, thúy */
    int chinh_ta;    /* 1: chỉ bỏ dấu khi còn là âm tiết tiếng Việt */
    int khoi_phuc;   /* 1: trả lại đúng phím đã bấm khi không phải tiếng Việt */
    int tu_do;       /* 1: bỏ dấu, thêm mũ ở cuối tiếng vẫn được */
    int w_la_u;      /* 1: phím w đứng riêng thành ư */
    int ngoac_vuong; /* 1: [ ] thành ơ ư */
    int go_tat;      /* 1: bật gõ tắt */
} tk_tuy_chon;

typedef struct { uint8_t goc, dau, hoa, tu_w; } tk_chu;

typedef struct {
    tk_chu chu[TK_MAX_TU];
    int n;
    int thanh;                   /* 0 ngang 1 sắc 2 huyền 3 hỏi 4 ngã 5 nặng */
    char phim[TK_MAX_TU * 2];    /* phím người dùng đã bấm cho tiếng này */
    int sp;
    int tho;                     /* 1: đã trả về phím thô, không biến đổi nữa */
    int khong_mu;                /* đã bấm ba lần (xoong, quần soóc): không thêm mũ nữa */
    int giu_thanh;               /* sau khi xoá lùi: vị trí dấu thanh + 1, 0 = tự đặt */
} tk_tieng;

typedef struct {
    tk_tuy_chon tc;
    tk_tieng t, truoc;           /* tiếng đang gõ và tiếng vừa xong */
    uint32_t hien[TK_MAX_TU * 2];/* chữ đang nằm trên màn hình của tiếng này */
    int sh;
    int co_truoc;                /* còn sửa được tiếng trước bằng phím Xoá lùi */
    int thoat;                   /* VIQR: vừa gõ \ để lấy dấu câu thường */
} tk_may;

typedef struct {
    int nuot;                    /* 1: không cho phím gốc đi tiếp */
    int xoa;                     /* số lần xoá lùi cần gửi */
    int n;                       /* số ký tự cần chèn */
    uint32_t chu[TK_MAX_RA];
} tk_ra;

void tk_mac_dinh(tk_tuy_chon *tc);
void tk_khoi_tao(tk_may *m, const tk_tuy_chon *tc);
void tk_dat_lai(tk_may *m);                       /* đổi cửa sổ, bấm chuột, phím mũi tên */
void tk_phim(tk_may *m, uint32_t ky_tu, tk_ra *ra);
void tk_xoa_lui(tk_may *m, tk_ra *ra);
void tk_chot(tk_may *m, tk_ra *ra);               /* trước Enter, Tab */
void tk_dao_tu(tk_may *m, tk_ra *ra);             /* đổi qua lại: có dấu <-> phím đã bấm */

/* Gõ tắt: một bảng dùng chung, chuỗi UTF-8. */
void tk_tat_xoa_het(void);
int  tk_tat_them(const char *viet, const char *day_du);
void tk_bien(const char *ten, const char *gia_tri); /* {ngay} {gio} {thu} ... */

/* Từ người dùng muốn giữ nguyên phím đã bấm (tên riêng, tiếng Anh...). */
void tk_giu_xoa_het(void);
int  tk_giu_them(const char *tu);

/* Chuyển mã văn bản UTF-8. Trả số byte đã ghi (không tính 0 cuối), -1 nếu thiếu chỗ. */
int tk_doi_ma(const char *vao, int tu_ma, int sang_ma, char *ra, int toi_da);

int tk_am_tiet_dung(const char *utf8);

/* Đọc số nguyên thành chữ: "1.250.000" -> "Một triệu hai trăm năm mươi nghìn đồng".
 * Bỏ qua dấu chấm, dấu phẩy, khoảng trắng phân nhóm. Trả -1 nếu không phải số nguyên hoặc quá 18 chữ số. */
int tk_doc_so(const char *so, const char *don_vi, char *ra, int toi_da);            /* 1 nếu là âm tiết tiếng Việt */
uint32_t tk_chu_hoa(uint32_t c);
uint32_t tk_chu_thuong(uint32_t c);
#endif
