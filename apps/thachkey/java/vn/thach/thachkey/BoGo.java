package vn.thach.thachkey;

/** Giữ chữ đang gõ dở và quyết định lúc nào gửi cho ứng dụng. Không phụ thuộc Android nên thử được trên máy tính. */
final class BoGo {
    interface ManHinh {
        void dangGo(String s);   // thay đoạn đang gõ (gạch chân)
        void gui(String s);      // chốt: thay đoạn đang gõ bằng s
        void xoaLui();           // xoá một ký tự đã chốt
    }

    final StringBuilder chu = new StringBuilder();
    boolean tiengViet = true;
    boolean goThang;             // ô mật khẩu, email, địa chỉ web: không ghép dấu
    private final ManHinh m;

    BoGo(ManHinh m) { this.m = m; }

    private boolean ap(int[] r) {
        if (r[0] == 0) return false;
        chu.setLength(Math.max(0, chu.length() - r[1]));
        for (int i = 0; i < r[2]; i++) chu.appendCodePoint(r[3 + i]);
        return true;
    }

    private void guiHet() {
        if (chu.length() > 0) { String s = chu.toString(); chu.setLength(0); m.gui(s); }
    }

    void phim(int c) {
        if (goThang || !tiengViet || c > 0xFFFF) { chot(); m.gui(new String(Character.toChars(c))); return; }
        if (!ap(Loi.phim(c))) chu.appendCodePoint(c);
        if (Loi.dangGo() > 0) m.dangGo(chu.toString()); else guiHet();
    }

    /** Trước Enter, đổi Việt/Anh, di chuyển con trỏ. */
    void chot() {
        if (chu.length() > 0) ap(Loi.chot());
        guiHet();
        Loi.datLai();
    }

    void xoa() {
        if (chu.length() == 0) { Loi.datLai(); m.xoaLui(); return; }
        if (!ap(Loi.xoaLui())) chu.setLength(chu.length() - 1);
        m.dangGo(chu.toString());
    }

    /** Đổi qua lại giữa chữ có dấu và đúng các phím đã bấm. */
    void daoTu() {
        if (chu.length() == 0) return;
        if (ap(Loi.daoTu())) m.dangGo(chu.toString());
    }

    void huy() { chu.setLength(0); Loi.datLai(); }
}
