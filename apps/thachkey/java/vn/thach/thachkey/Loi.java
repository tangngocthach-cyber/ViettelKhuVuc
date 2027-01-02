package vn.thach.thachkey;

import java.nio.charset.StandardCharsets;

/** Lõi gõ tiếng Việt viết bằng C, dùng chung với bản Windows và Linux. */
final class Loi {
    static { System.loadLibrary("thachkey"); }

    static native void cauHinh(int[] v);   // kiểu, bảng mã, dấu mới, chính tả, khôi phục, tự do, w là ư, ngoặc vuông, gõ tắt (-1: mặc định)
    static native int[] phim(int kyTu);    // {nuốt, số xoá, số chữ, chữ...}
    static native int[] xoaLui();
    static native int[] chot();
    static native int[] daoTu();
    static native int dangGo();
    static native void datLai();
    static native void tatXoa();
    private static native void tatThem(byte[] vietTat, byte[] dayDu);

    /** Mỗi dòng "viết tắt=nội dung đầy đủ"; dòng bắt đầu bằng # là ghi chú. */
    static void napGoTat(String vanBan) {
        tatXoa();
        for (String d : vanBan.split("\n")) {
            int i = d.indexOf('=');
            if (i <= 0 || d.trim().startsWith("#")) continue;
            String a = d.substring(0, i).trim(), b = d.substring(i + 1).replace("\r", "");
            if (!a.isEmpty() && !b.isEmpty()) tatThem((a + "\0").getBytes(StandardCharsets.UTF_8), (b + "\0").getBytes(StandardCharsets.UTF_8));
        }
    }
}
