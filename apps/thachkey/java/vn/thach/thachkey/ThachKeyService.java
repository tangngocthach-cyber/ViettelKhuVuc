package vn.thach.thachkey;

import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Intent;
import android.inputmethodservice.InputMethodService;
import android.text.InputType;
import android.view.KeyEvent;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import android.view.inputmethod.InputMethodManager;

/** Bàn phím Thachlio Type. Không xin quyền mạng, không ghi lại chữ gõ. */
public class ThachKeyService extends InputMethodService implements BanPhim.Nghe, BoGo.ManHinh {
    private BoGo bo;
    private CauHinh ch;
    private BanPhim bp;
    private boolean vuaCach;

    @Override public void onCreate() {
        super.onCreate();
        ch = new CauHinh(this);
        bo = new BoGo(this);
        ch.napLoi();
        bo.tiengViet = ch.co("viet", true);
    }

    @Override public View onCreateInputView() {
        bp = new BanPhim(this, this);
        veLai();
        return bp;
    }

    private void veLai() {
        if (bp == null) return;
        bp.uiEnglish = ch.co("ui_english", false);
        bp.datViet(bo.tiengViet);
        bp.datLuaChon(GiaoDien.mau(this, ch.giaoDien()), ch.co("hangSo", false), ch.co("rung", true), CauHinh.KIEU[ch.kieu()]);
    }

    @Override public void onStartInputView(EditorInfo info, boolean lapLai) {
        super.onStartInputView(info, lapLai);
        bo.huy();
        vuaCach = false;
        ch.napLoi();
        int loai = info.inputType & InputType.TYPE_MASK_CLASS, kieu = info.inputType & InputType.TYPE_MASK_VARIATION;
        boolean mk = (loai == InputType.TYPE_CLASS_TEXT && (kieu == InputType.TYPE_TEXT_VARIATION_PASSWORD
                || kieu == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD || kieu == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD))
                || (loai == InputType.TYPE_CLASS_NUMBER && kieu == InputType.TYPE_NUMBER_VARIATION_PASSWORD);
        boolean diaChi = loai == InputType.TYPE_CLASS_TEXT && (kieu == InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS
                || kieu == InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS || kieu == InputType.TYPE_TEXT_VARIATION_URI);
        bo.goThang = mk || diaChi || info.inputType == InputType.TYPE_NULL;
        int hd = info.imeOptions & EditorInfo.IME_MASK_ACTION;
        boolean uiEnglish = ch.co("ui_english", false);
        String enter = "↵";
        if ((info.imeOptions & EditorInfo.IME_FLAG_NO_ENTER_ACTION) == 0) {
            if (hd == EditorInfo.IME_ACTION_SEARCH) enter = (uiEnglish ? "Find" : "Tìm");
            else if (hd == EditorInfo.IME_ACTION_SEND) enter = (uiEnglish ? "Send" : "Gửi");
            else if (hd == EditorInfo.IME_ACTION_GO) enter = (uiEnglish ? "Go" : "Đi");
            else if (hd == EditorInfo.IME_ACTION_NEXT) enter = (uiEnglish ? "Next" : "Tiếp");
            else if (hd == EditorInfo.IME_ACTION_DONE) enter = (uiEnglish ? "Done" : "Xong");
        }
        veLai();
        if (bp != null) {
            bp.datTrang(loai == InputType.TYPE_CLASS_NUMBER || loai == InputType.TYPE_CLASS_PHONE || loai == InputType.TYPE_CLASS_DATETIME
                    ? BanPhim.TRANG_SO : BanPhim.TRANG_CHU);
            bp.datEnter(enter);
        }
        tuHoa();
    }

    @Override public void onWindowShown() {
        super.onWindowShown();
        if (bp != null) bp.postDelayed(bp::ghiLai, 700);      // vị trí phím sau khi cửa sổ đã đứng yên (chỉ dùng khi kiểm thử)
    }

    @Override public void onFinishInputView(boolean ketThuc) {
        super.onFinishInputView(ketThuc);
        if (bp != null) bp.dung_cham();
        bo.huy();
    }

    @Override public boolean onEvaluateFullscreenMode() { return false; }

    @Override public void onUpdateSelection(int a, int b, int c, int e, int dau, int cuoi) {
        super.onUpdateSelection(a, b, c, e, dau, cuoi);
        if (bo.chu.length() == 0) return;
        if (cuoi >= 0 && (c != cuoi || e != cuoi)) {          // người dùng chạm sang chỗ khác
            InputConnection ic = getCurrentInputConnection();
            if (ic != null) ic.finishComposingText();
            bo.huy();
        } else if (cuoi < 0 && c == 0 && e == 0) {            // ứng dụng đã xoá ô nhập
            bo.huy();
        }
    }

    private void tuHoa() {
        InputConnection ic = getCurrentInputConnection();
        EditorInfo info = getCurrentInputEditorInfo();
        if (bp == null || ic == null || info == null) return;
        boolean hoa = ch.co("tuHoa", true) && !bo.goThang && bo.chu.length() == 0 && ic.getCursorCapsMode(info.inputType) != 0;
        bp.datHoa(hoa);
    }

    @Override public void chu(String s) {
        vuaCach = false;
        if (s.codePointCount(0, s.length()) == 1) bo.phim(s.codePointAt(0));
        else { bo.chot(); gui(s); }
        tuHoa();
    }

    private void cach() {
        InputConnection ic = getCurrentInputConnection();
        if (vuaCach && ic != null && !bo.goThang && ch.co("haiCach", true)) {
            CharSequence t = ic.getTextBeforeCursor(2, 0);
            if (t != null && t.length() == 2 && t.charAt(1) == ' ' && Character.isLetterOrDigit(t.charAt(0))) {
                ic.deleteSurroundingText(1, 0);
                bo.phim('.');
                bo.phim(' ');
                vuaCach = false;
                return;
            }
        }
        bo.phim(' ');
        vuaCach = true;
    }

    @Override public void lenh(String ma) {
        InputConnection ic = getCurrentInputConnection();
        switch (ma) {
            case "CACH": cach(); tuHoa(); return;
            case "XOA": bo.xoa(); tuHoa(); break;
            case "ENTER": bo.chot(); sendKeyChar('\n'); tuHoa(); break;
            case "VIET":
                bo.chot();
                bo.tiengViet = !bo.tiengViet;
                ch.dat("viet", bo.tiengViet);
                veLai();
                break;
            case "KIEU":
                bo.chot();
                ch.dat("kieu", (ch.kieu() + 1) % CauHinh.KIEU.length);
                ch.napLoi();
                veLai();
                break;
            case "TRA_PHIM": bo.daoTu(); break;
            case "DAN": {
                ClipboardManager cb = (ClipboardManager) getSystemService(CLIPBOARD_SERVICE);
                ClipData d = cb == null ? null : cb.getPrimaryClip();
                if (d != null && d.getItemCount() > 0) {
                    CharSequence s = d.getItemAt(0).coerceToText(this);
                    if (s != null && ic != null) { bo.chot(); ic.commitText(s, 1); }
                }
                break;
            }
            case "CHON": {
                bo.chot();
                InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
                if (imm != null) imm.showInputMethodPicker();
                break;
            }
            case "CAI_DAT":
                bo.chot();
                startActivity(new Intent(this, CaiDat.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                break;
            case "AN": bo.chot(); requestHideSelf(0); break;
            default: break;
        }
        vuaCach = false;
    }

    @Override public void diConTro(int buoc) {
        bo.chot();
        sendDownUpKeyEvents(buoc > 0 ? KeyEvent.KEYCODE_DPAD_RIGHT : KeyEvent.KEYCODE_DPAD_LEFT);
    }

    // ---- BoGo.ManHinh
    @Override public void dangGo(String s) {
        InputConnection ic = getCurrentInputConnection();
        if (ic == null) return;
        ic.setComposingText(s, 1);
        if (s.isEmpty()) ic.finishComposingText();
    }

    @Override public void gui(String s) {
        InputConnection ic = getCurrentInputConnection();
        if (ic != null) ic.commitText(s, 1);
    }

    @Override public void xoaLui() { sendDownUpKeyEvents(KeyEvent.KEYCODE_DEL); }
}
