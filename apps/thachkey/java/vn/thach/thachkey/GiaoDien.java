package vn.thach.thachkey;

import android.content.Context;
import android.content.res.Configuration;

/** Bảng màu bàn phím: nền, phím, phím chức năng, chữ, màu nhấn, chữ nhỏ, chữ trên màu nhấn. */
final class GiaoDien {
    static final String[] TEN = {"Theo máy", "Sáng", "Tối", "Đỏ Viettel", "Xanh biển", "Hồng sen", "Đen tuyền"};
    private static final int[][] MAU = {
        null,
        {0xFFE8EAED, 0xFFFFFFFF, 0xFFCDD2DA, 0xFF1F2328, 0xFF1A73E8, 0xFF6B7280, 0xFFFFFFFF},
        {0xFF202124, 0xFF3C4043, 0xFF2D2F33, 0xFFF1F3F4, 0xFF8AB4F8, 0xFF9AA0A6, 0xFF10233F},
        {0xFF8E0A20, 0xFFFFFFFF, 0xFFF3C9CF, 0xFF33070D, 0xFFEE0033, 0xFF9A5660, 0xFFFFFFFF},
        {0xFF0E4D6F, 0xFFE9F6FC, 0xFFA9D3E8, 0xFF07283A, 0xFF0288D1, 0xFF4B7285, 0xFFFFFFFF},
        {0xFFF8D7E3, 0xFFFFFFFF, 0xFFF1B3C8, 0xFF4A1528, 0xFFD6336C, 0xFF9C5E74, 0xFFFFFFFF},
        {0xFF000000, 0xFF1C1C1E, 0xFF0F0F10, 0xFFEDEDED, 0xFF30D158, 0xFF7C7C80, 0xFF002B0C},
    };

    static int[] mau(Context c, int i) {
        if (i <= 0 || i >= MAU.length) {
            boolean toi = (c.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;
            i = toi ? 2 : 1;
        }
        return MAU[i];
    }
}
