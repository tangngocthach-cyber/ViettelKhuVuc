package vn.thach.thachkey;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.provider.Settings;
import android.text.InputType;
import android.view.View;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.RadioButton;
import android.widget.RadioGroup;
import android.widget.ScrollView;
import android.widget.TextView;

/** Màn hình cài đặt: bật bàn phím, thử gõ, chọn kiểu gõ, giao diện, gõ tắt. */
public class CaiDat extends Activity {
    private CauHinh ch;
    private boolean uiEnglish;
    private EditText thu;
    private static final String UI_LANG = "ui_english";
    private static final String TEST_DRAFT = "test_draft";
    private TextView trangThai;
    private LinearLayout cot;
    private EditText goTat;
    private RadioGroup nhomKieu;
    private android.content.SharedPreferences.OnSharedPreferenceChangeListener nghe;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        ch = new CauHinh(this);
        uiEnglish = ch.co(UI_LANG, false);
        cot = new LinearLayout(this);
        cot.setOrientation(LinearLayout.VERTICAL);
        cot.setPadding(dp(18), dp(10), dp(18), dp(30));
        ScrollView cuon = new ScrollView(this);
        cuon.addView(cot);
        cuon.setOnApplyWindowInsetsListener((v, in) -> {
            @SuppressWarnings("deprecation") int t = in.getSystemWindowInsetTop(), d = in.getSystemWindowInsetBottom();
            v.setPadding(0, t, 0, d);
            return in;
        });
        setContentView(cuon);

        tieuDe("Thachlio Type " + phienBan());
        muc("Ngôn ngữ giao diện / Language");
        nhom(new String[]{"Tiếng Việt", "English"}, uiEnglish ? 1 : 0, i -> {
            if ((i == 1) == uiEnglish || isFinishing()) return;
            if (goTat != null) ch.datGoTat(goTat.getText().toString());
            ch.dat(UI_LANG, i == 1);
            recreate();
        });
        chu((uiEnglish ? "Vietnamese keyboard for Telex, VNI and VIQR. No network permission is requested. Your typing stays on this device." : "Bộ gõ tiếng Việt Telex, VNI, VIQR. Ứng dụng không xin quyền mạng: chữ bạn gõ không rời khỏi máy."));
        trangThai = chu("");
        nut((uiEnglish ? "1. Enable Thachlio Type in Settings" : "1. Bật Thachlio Type trong Cài đặt"), v -> startActivity(new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS)));
        nut((uiEnglish ? "2. Select Thachlio Type as your keyboard" : "2. Chọn Thachlio Type làm bàn phím"), v -> {
            InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
            if (imm != null) imm.showInputMethodPicker();
        });

        muc((uiEnglish ? "Try typing" : "Thử gõ"));
        thu = o((uiEnglish ? "Try typing xin chaof Vieetj Nam" : "Ví dụ: xin chaof Vieetj Nam"), InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES, 2);
        thu.setContentDescription(uiEnglish ? "Typing practice" : "Thử gõ");
        if (b != null && b.containsKey(TEST_DRAFT)) {
            thu.setText(b.getCharSequence(TEST_DRAFT));
            thu.setSelection(thu.length());
        }

        muc((uiEnglish ? "Typing method" : "Kiểu gõ"));
        nhomKieu = nhom(CauHinh.KIEU, ch.kieu(), i -> ch.dat("kieu", i));
        nghe = (p, k) -> {                       // đổi kiểu gõ trên bàn phím thì ô chọn đổi theo
            if ("kieu".equals(k)) ((RadioButton) nhomKieu.getChildAt(ch.kieu())).setChecked(true);
        };
        ch.p.registerOnSharedPreferenceChangeListener(nghe);
        o("dauMoi", false, (uiEnglish ? "Modern tone placement (hoà, thuý)" : "Đặt dấu kiểu mới (hoà, thuý)"));
        o("chinhTa", true, (uiEnglish ? "Check spelling" : "Kiểm tra chính tả"));
        o("khoiPhuc", true, (uiEnglish ? "Restore raw keystrokes for non-Vietnamese words" : "Trả lại phím đã bấm khi không phải tiếng Việt"));
        o("tuDo", true, (uiEnglish ? "Allow tone marks at the end of a syllable" : "Bỏ dấu ở cuối tiếng"));
        o("wLaU", true, (uiEnglish ? "Use a standalone w for ư" : "Phím w đứng riêng thành ư"));
        o("ngoacVuong", false, (uiEnglish ? "Use [ and ] for ơ and ư" : "Phím [ ] thành ơ ư"));

        muc((uiEnglish ? "Keyboard" : "Bàn phím"));
        o("hangSo", false, (uiEnglish ? "Show the number row" : "Hiện hàng phím số"));
        o("rung", true, (uiEnglish ? "Vibrate on keypress" : "Rung khi bấm"));
        o("tuHoa", true, (uiEnglish ? "Capitalize the first word of a sentence" : "Tự viết hoa đầu câu"));
        o("haiCach", true, (uiEnglish ? "Double-tap space to insert a period" : "Bấm cách hai lần thành dấu chấm"));

        muc((uiEnglish ? "Keyboard theme" : "Giao diện bàn phím"));
        nhom(uiEnglish ? new String[]{"System","Light","Dark","Viettel red","Ocean blue","Lotus pink","Pure black"} : GiaoDien.TEN, ch.giaoDien(), i -> ch.dat("giaoDien", i));

        muc((uiEnglish ? "Text shortcuts" : "Gõ tắt"));
        chu((uiEnglish ? "One per line, using shortcut=text. For example, vn=Việt Nam" : "Mỗi dòng một mục, dạng viết tắt=nội dung. Ví dụ: vn=Việt Nam"));
        goTat = o("vn=Việt Nam", InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_FLAG_MULTI_LINE | InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS, 3);
        goTat.setText(ch.goTat());

        muc((uiEnglish ? "Tips" : "Mẹo dùng"));
        chu((uiEnglish ? "• Hold a key for the number or symbol in the corner.\n• Swipe on the spacebar to move the cursor.\n" : "• Giữ phím để ra số và ký hiệu nhỏ ở góc.\n• Vuốt ngang trên phím cách để đưa con trỏ.\n")
                + (uiEnglish ? "• Restore returns the current word to the original keystrokes.\n• Double-tap ⇧ for Caps Lock.\n• Tap the typing method on the toolbar to change it." : "• Trả phím: đổi chữ đang gõ về đúng các phím đã bấm.\n• Bấm ⇧ hai lần để khoá chữ hoa.\n• Bấm ô Telex trên thanh công cụ để đổi kiểu gõ."));
        chu("© Tăng Ngọc Thạch · viettelkhuvuc.com");
    }

    @Override protected void onSaveInstanceState(Bundle state) {
        if (thu != null) state.putCharSequence(TEST_DRAFT, thu.getText().toString());
        super.onSaveInstanceState(state);
    }

    @Override protected void onDestroy() {
        if (ch != null && nghe != null) ch.p.unregisterOnSharedPreferenceChangeListener(nghe);
        super.onDestroy();
    }

    @Override protected void onPause() {
        super.onPause();
        if (goTat != null) ch.datGoTat(goTat.getText().toString());
    }

    @Override public void onWindowFocusChanged(boolean co) {
        super.onWindowFocusChanged(co);
        if (!co) return;
        InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
        boolean bat = false;
        if (imm != null)
            for (InputMethodInfo i : imm.getEnabledInputMethodList())
                if (i.getPackageName().equals(getPackageName())) bat = true;
        String dang = Settings.Secure.getString(getContentResolver(), Settings.Secure.DEFAULT_INPUT_METHOD);
        boolean chon = dang != null && dang.startsWith(getPackageName() + "/");
        trangThai.setText(chon ? (uiEnglish ? "✅ Thachlio Type is the current keyboard." : "✅ Thachlio Type đang là bàn phím của máy.") : bat ? (uiEnglish ? "Enabled. Use step 2 to select Thachlio Type." : "Đã bật. Bấm bước 2 để chọn.") : (uiEnglish ? "Disabled. Start with step 1." : "Chưa bật. Bấm bước 1."));
    }

    private String phienBan() {
        try { return getPackageManager().getPackageInfo(getPackageName(), 0).versionName; }
        catch (Exception e) { return ""; }
    }

    private int dp(int v) { return (int) (v * getResources().getDisplayMetrics().density); }

    private TextView chu(String s) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(15);
        t.setPadding(0, dp(6), 0, dp(6));
        cot.addView(t);
        return t;
    }

    private void tieuDe(String s) { TextView t = chu(s); t.setTextSize(24); t.setTypeface(null, android.graphics.Typeface.BOLD); }

    private void muc(String s) { TextView t = chu(s); t.setTextSize(18); t.setTypeface(null, android.graphics.Typeface.BOLD); t.setPadding(0, dp(18), 0, dp(4)); }

    private void nut(String s, View.OnClickListener l) {
        Button b = new Button(this);
        b.setText(s);
        b.setAllCaps(false);
        b.setOnClickListener(l);
        cot.addView(b);
    }

    private EditText o(String goiY, int loai, int dong) {
        EditText e = new EditText(this);
        e.setHint(goiY);
        e.setInputType(loai);
        e.setMinLines(dong);
        cot.addView(e);
        return e;
    }

    private void o(String khoa, boolean md, String nhan) {
        CheckBox c = new CheckBox(this);
        c.setText(nhan);
        c.setChecked(ch.co(khoa, md));
        c.setOnCheckedChangeListener((v, co) -> ch.dat(khoa, co));
        cot.addView(c);
    }

    private interface Chon { void chon(int i); }

    private RadioGroup nhom(String[] ten, int dangChon, Chon l) {
        RadioGroup g = new RadioGroup(this);
        for (int i = 0; i < ten.length; i++) {
            RadioButton r = new RadioButton(this);
            r.setText(ten[i]);
            r.setId(View.generateViewId());
            g.addView(r);
            if (i == dangChon) g.check(r.getId());
        }
        g.setOnCheckedChangeListener((v, id) -> {
            for (int i = 0; i < v.getChildCount(); i++) if (v.getChildAt(i).getId() == id) l.chon(i);
        });
        cot.addView(g);
        return g;
    }
}
