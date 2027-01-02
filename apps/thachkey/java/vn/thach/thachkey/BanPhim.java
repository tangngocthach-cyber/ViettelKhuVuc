package vn.thach.thachkey;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.util.SparseArray;
import android.view.HapticFeedbackConstants;
import android.view.MotionEvent;
import android.view.View;
import android.view.WindowInsets;

import java.util.ArrayList;
import java.util.List;

/** Bàn phím vẽ trực tiếp lên một khung nhìn: nhẹ, nhanh, đổi màu được. */
final class BanPhim extends View {
    interface Nghe {
        void chu(String s);          // một phím chữ, số hoặc dấu
        void lenh(String ma);        // XOA, CACH, ENTER, VIET, CAI_DAT, AN, DAN, TRA_PHIM, KIEU, CHON
        void diConTro(int buoc);     // vuốt ngang trên phím cách
    }

    static final int TRANG_CHU = 0, TRANG_SO = 1, TRANG_KH = 2, TRANG_MAT = 3;

    private static final class Phim {
        final String nhan, ma, phu; final float rong; final boolean chucNang;
        final RectF o = new RectF();
        Phim(String nhan, String ma, String phu, float rong, boolean chucNang) {
            this.nhan = nhan; this.ma = ma; this.phu = phu; this.rong = rong; this.chucNang = chucNang;
        }
    }

    private static final class Cham {
        Phim p; float x0, x; boolean xong, vuot; Runnable giu;
    }

    private final Nghe nghe;
    private final Paint son = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Handler h = new Handler(Looper.getMainLooper());
    private final List<List<Phim>> hang = new ArrayList<>();
    private final SparseArray<Cham> dang = new SparseArray<>();
    private final float d;
    private int[] mau;
    private int trang = TRANG_CHU, shift, dayDuoi;   // shift: 0 thường, 1 một chữ, 2 khoá hoa
    private long lucShift;
    private boolean hangSo, rung = true, viet = true, daGhiViTri;
    private String kieu = "Telex", nhanEnter = "↵";

    BanPhim(Context c, Nghe nghe) {
        super(c);
        this.nghe = nghe;
        d = c.getResources().getDisplayMetrics().density;
        mau = GiaoDien.mau(c, 0);
        setOnApplyWindowInsetsListener((v, in) -> {
            @SuppressWarnings("deprecation") int b = in.getSystemWindowInsetBottom();
            if (b != dayDuoi) { dayDuoi = b; requestLayout(); }
            return in;
        });
        dung();
    }

    void datLuaChon(int[] mau, boolean hangSo, boolean rung, String kieu) {
        this.mau = mau; this.hangSo = hangSo; this.rung = rung; this.kieu = kieu;
        dung();
    }

    void datViet(boolean v) { if (viet != v) { viet = v; dung(); } }
    void datEnter(String s) { nhanEnter = s; dung(); }
    void datTrang(int t) { if (trang != t) { trang = t; dung(); } }
    void datHoa(boolean hoa) { if (shift != 2 && shift != (hoa ? 1 : 0)) { shift = hoa ? 1 : 0; dung(); } }

    private static Phim phim(String s, String phu) { return new Phim(s, null, phu, 1, false); }
    private static Phim lenh(String nhan, String ma, float rong) { return new Phim(nhan, ma, null, rong, true); }

    private void them(Phim... ps) {
        List<Phim> l = new ArrayList<>();
        for (Phim p : ps) l.add(p);
        hang.add(l);
    }

    private void themChu(String chu, String phu, Phim truoc, Phim sau, float le) {
        List<Phim> l = new ArrayList<>();
        if (le > 0) l.add(new Phim("", "TRONG", null, le, true));
        if (truoc != null) l.add(truoc);
        for (int i = 0; i < chu.length(); i++)
            l.add(phim(String.valueOf(chu.charAt(i)), phu != null && i < phu.length() ? String.valueOf(phu.charAt(i)) : null));
        if (sau != null) l.add(sau);
        if (le > 0) l.add(new Phim("", "TRONG", null, le, true));
        hang.add(l);
    }

    boolean uiEnglish;
    private void dung() {
        hang.clear();
        daGhiViTri = false;
        them(lenh(viet ? "Tiếng Việt" : "English", "VIET", 2.4f), lenh(kieu, "KIEU", 1.7f), lenh((uiEnglish ? "Restore" : "Trả phím"), "TRA_PHIM", 2),
             lenh((uiEnglish ? "Paste" : "Dán"), "DAN", 1.2f), lenh("☺", "MAT", 1), lenh("⚙", "CAI_DAT", 1), lenh("▾", "AN", 1));
        if (trang == TRANG_CHU) {
            if (hangSo) themChu("1234567890", null, null, null, 0);
            themChu("qwertyuiop", hangSo ? null : "1234567890", null, null, 0);
            themChu("asdfghjkl", "@#$_&-+()", null, null, .5f);
            themChu("zxcvbnm", "*\"':;!?", lenh(shift == 2 ? "⇪" : "⇧", "SHIFT", 1.5f), lenh("⌫", "XOA", 1.5f), 0);
            them(lenh("?123", "SO", 1.5f), lenh("🌐", "CHON", 1), phim(",", "!"), new Phim("Thachlio Type", "CACH", null, 4, false),
                 phim(".", "?"), lenh(nhanEnter, "ENTER", 1.5f));
        } else if (trang == TRANG_MAT) {
            String[][] e = {{"😀", "😂", "🤣", "😊", "😍", "😘", "😎", "🤔"}, {"😢", "😭", "😡", "😱", "🥳", "😴", "🤝", "🙏"},
                            {"👍", "👎", "👏", "💪", "👌", "✌️", "❤️", "💯"}, {"🎉", "🎁", "🌹", "☕", "🔥", "✅", "❌", "⭐"}};
            for (String[] r : e) {
                List<Phim> l = new ArrayList<>();
                for (String s : r) l.add(phim(s, null));
                hang.add(l);
            }
            them(lenh("ABC", "CHU", 2), new Phim("Thachlio Type", "CACH", null, 4, false), lenh("⌫", "XOA", 2));
        } else {
            boolean kh = trang == TRANG_KH;
            themChu(kh ? "~`|•√π÷×¶∆" : "1234567890", null, null, null, 0);
            themChu(kh ? "£€¥₫^°={}\\" : "@#₫_&-+()/", null, null, null, 0);
            themChu(kh ? "%©®™✓[]" : "*\"':;!?", null, lenh(kh ? "?123" : "=\\<", kh ? "SO" : "KH", 1.5f), lenh("⌫", "XOA", 1.5f), 0);
            them(lenh("ABC", "CHU", 1.5f), phim(kh ? "<" : ",", null), lenh("🌐", "CHON", 1), new Phim("Thachlio Type", "CACH", null, 4, false),
                 phim(kh ? ">" : ".", null), lenh(nhanEnter, "ENTER", 1.5f));
        }
        requestLayout();
        invalidate();
    }

    private float caoHang() {
        boolean ngang = getResources().getDisplayMetrics().widthPixels > getResources().getDisplayMetrics().heightPixels;
        return (ngang ? 38 : 52) * d;
    }

    @Override protected void onMeasure(int w, int hh) {
        float cao = 40 * d + (hang.size() - 1) * caoHang() + 6 * d + dayDuoi;
        setMeasuredDimension(MeasureSpec.getSize(w), (int) cao);
    }

    private void xep() {
        float W = getWidth(), y = 2 * d;
        for (int i = 0; i < hang.size(); i++) {
            List<Phim> l = hang.get(i);
            float tong = 0;
            for (Phim p : l) tong += p.rong;
            float cao = i == 0 ? 40 * d : caoHang(), x = 0;
            for (Phim p : l) {
                float r = W * p.rong / tong;
                p.o.set(x, y, x + r, y + cao);
                x += r;
            }
            y += cao;
        }
    }

    @Override protected void onDraw(Canvas c) {
        xep();
        c.drawColor(mau[0]);

        son.setTextAlign(Paint.Align.CENTER);
        for (int i = 0; i < hang.size(); i++) {
            for (Phim p : hang.get(i)) {
                if ("TRONG".equals(p.ma)) continue;
                boolean an = dangNhan(p);
                boolean nhan = "ENTER".equals(p.ma) || ("SHIFT".equals(p.ma) && shift > 0) || ("VIET".equals(p.ma) && viet);
                RectF o = new RectF(p.o);
                o.inset(2.5f * d, i == 0 ? 4 * d : 4.5f * d);
                son.setColor(nhan ? mau[4] : p.chucNang ? mau[2] : mau[1]);
                if (an) son.setColor(mau[4]);
                c.drawRoundRect(o, 7 * d, 7 * d, son);
                son.setColor(nhan || an ? mau[6] : mau[3]);
                boolean chu = p.ma == null && p.nhan.length() == 1 && Character.isLetter(p.nhan.charAt(0));
                String s = chu && shift > 0 ? p.nhan.toUpperCase() : p.nhan;
                float co = i == 0 ? 13.5f : p.ma == null ? 22 : "CACH".equals(p.ma) ? 13 : s.length() > 2 ? 14 : 18;
                son.setTextSize(co * d);
                son.setTypeface(i == 0 || p.chucNang ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
                if ("CACH".equals(p.ma)) son.setColor(an ? mau[6] : mau[5]);
                c.drawText(s, o.centerX(), o.centerY() - (son.ascent() + son.descent()) / 2, son);
                if (p.phu != null) {
                    son.setTextSize(10 * d);
                    son.setTypeface(Typeface.DEFAULT);
                    son.setColor(an ? mau[6] : mau[5]);
                    c.drawText(p.phu, o.right - 7 * d, o.top + 11 * d, son);
                }
            }
        }
        ghiViTri();
    }

    void ghiLai() { daGhiViTri = false; invalidate(); }

    @Override protected void onSizeChanged(int w, int h, int cw, int ch) { daGhiViTri = false; }

    /** Chỉ khi bật cờ kiểm thử (adb shell setprop log.tag.ThachKeyVT DEBUG): ghi toạ độ phím, không ghi chữ gõ. */
    private void ghiViTri() {
        if (daGhiViTri || !Log.isLoggable("ThachKeyVT", Log.DEBUG)) return;
        daGhiViTri = true;
        int[] g = new int[2];
        getLocationOnScreen(g);
        Log.d("ThachKeyVT", "LE_DUOI " + dayDuoi + " " + getHeight());
        for (List<Phim> l : hang)
            for (Phim p : l)
                if (!"TRONG".equals(p.ma))
                    Log.d("ThachKeyVT", (p.ma != null ? p.ma : p.nhan) + " " + (int) (g[0] + p.o.centerX()) + " " + (int) (g[1] + p.o.centerY()));
    }

    private boolean dangNhan(Phim p) {
        for (int i = 0; i < dang.size(); i++) if (dang.valueAt(i).p == p && !dang.valueAt(i).xong) return true;
        return false;
    }

    private Phim tim(float x, float y) {
        for (List<Phim> l : hang)
            for (Phim p : l)
                if (p.o.contains(x, y)) {
                    if (!"TRONG".equals(p.ma)) return p;
                    int i = l.indexOf(p);           // khoảng lề của hàng a-l: lấy phím sát bên
                    return l.get(i == 0 ? 1 : i - 1);
                }
        return null;
    }

    private void goi(Phim p) {
        if (p.ma == null) {
            boolean chu = p.nhan.length() == 1 && Character.isLetter(p.nhan.charAt(0));
            String s = chu && shift > 0 ? p.nhan.toUpperCase() : p.nhan;
            if (shift == 1 && chu) { shift = 0; daGhiViTri = false; }
            nghe.chu(s);
            return;
        }
        switch (p.ma) {
            case "SHIFT": {
                long now = System.currentTimeMillis();
                shift = shift == 2 ? 0 : now - lucShift < 350 ? 2 : shift == 1 ? 0 : 1;
                lucShift = now;
                dung();
                break;
            }
            case "SO": datTrang(TRANG_SO); break;
            case "KH": datTrang(TRANG_KH); break;
            case "CHU": datTrang(TRANG_CHU); break;
            case "MAT": datTrang(trang == TRANG_MAT ? TRANG_CHU : TRANG_MAT); break;
            default: nghe.lenh(p.ma);
        }
    }

    private void nhaPhim(Cham t) {
        if (t.giu != null) h.removeCallbacks(t.giu);
        if (t.xong) return;
        t.xong = true;
        if (t.p != null && !t.vuot && !"XOA".equals(t.p.ma)) goi(t.p);
    }

    @Override public boolean onTouchEvent(MotionEvent e) {
        int a = e.getActionMasked(), i = e.getActionIndex(), id = e.getPointerId(i);
        if (a == MotionEvent.ACTION_DOWN || a == MotionEvent.ACTION_POINTER_DOWN) {
            for (int k = 0; k < dang.size(); k++) nhaPhim(dang.valueAt(k));   // gõ gối ngón: phím trước ra trước
            final Cham t = new Cham();
            t.p = tim(e.getX(i), e.getY(i));
            t.x0 = t.x = e.getX(i);
            if (t.p == null) return true;
            dang.put(id, t);
            if (rung) performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP);
            if ("XOA".equals(t.p.ma)) {
                nghe.lenh("XOA");
                t.giu = new Runnable() {
                    @Override public void run() { nghe.lenh("XOA"); h.postDelayed(this, 55); }
                };
                h.postDelayed(t.giu, 400);
            } else if (t.p.phu != null || "CHON".equals(t.p.ma)) {
                t.giu = () -> {
                    if (t.xong) return;
                    t.xong = true;
                    performHapticFeedback(HapticFeedbackConstants.LONG_PRESS);
                    if (t.p.phu != null) nghe.chu(t.p.phu); else nghe.lenh("CAI_DAT");
                    invalidate();
                };
                h.postDelayed(t.giu, 350);
            }
        } else if (a == MotionEvent.ACTION_MOVE) {
            for (int k = 0; k < e.getPointerCount(); k++) {
                Cham t = dang.get(e.getPointerId(k));
                if (t == null || t.xong || !"CACH".equals(t.p.ma)) continue;
                float x = e.getX(k);
                if (!t.vuot && Math.abs(x - t.x0) > 24 * d) { t.vuot = true; t.x = x; }
                while (t.vuot && Math.abs(x - t.x) >= 13 * d) {
                    int b = x > t.x ? 1 : -1;
                    t.x += b * 13 * d;
                    nghe.diConTro(b);
                }
            }
        } else if (a == MotionEvent.ACTION_UP || a == MotionEvent.ACTION_POINTER_UP) {
            Cham t = dang.get(id);
            if (t != null) { nhaPhim(t); dang.remove(id); }
            performClick();
        } else if (a == MotionEvent.ACTION_CANCEL) {
            for (int k = 0; k < dang.size(); k++) if (dang.valueAt(k).giu != null) h.removeCallbacks(dang.valueAt(k).giu);
            dang.clear();
        }
        invalidate();
        return true;
    }

    @Override public boolean performClick() { return super.performClick(); }

    void dung_cham() {
        for (int k = 0; k < dang.size(); k++) if (dang.valueAt(k).giu != null) h.removeCallbacks(dang.valueAt(k).giu);
        dang.clear();
    }
}
