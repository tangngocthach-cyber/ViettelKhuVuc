package vn.thach.thachkey;

import android.content.Context;
import android.content.SharedPreferences;

/** Các lựa chọn của người dùng, lưu trong bộ nhớ riêng của ứng dụng. */
final class CauHinh {
    static final String[] KIEU = {"Telex", "VNI", "VIQR"};
    final SharedPreferences p;

    CauHinh(Context c) { p = c.getSharedPreferences("thachkey", Context.MODE_PRIVATE); }

    int kieu() { return p.getInt("kieu", 0); }
    boolean co(String khoa, boolean macDinh) { return p.getBoolean(khoa, macDinh); }
    void dat(String khoa, boolean v) { p.edit().putBoolean(khoa, v).apply(); }
    void dat(String khoa, int v) { p.edit().putInt(khoa, v).apply(); }
    int giaoDien() { return p.getInt("giaoDien", 0); }
    String goTat() { return p.getString("goTatChu", ""); }
    void datGoTat(String s) { p.edit().putString("goTatChu", s).apply(); }

    /** Đưa lựa chọn xuống lõi gõ. */
    void napLoi() {
        int goTat = goTat().trim().isEmpty() ? 0 : 1;
        Loi.cauHinh(new int[]{kieu(), -1, co("dauMoi", false) ? 1 : 0, co("chinhTa", true) ? 1 : 0, co("khoiPhuc", true) ? 1 : 0,
                co("tuDo", true) ? 1 : 0, co("wLaU", true) ? 1 : 0, co("ngoacVuong", false) ? 1 : 0, goTat});
        Loi.napGoTat(goTat());
    }
}
