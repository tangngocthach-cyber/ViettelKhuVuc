package vn.thach.kit;

import android.Manifest;
import android.app.Activity;
import android.content.ClipData;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.content.pm.ActivityInfo;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.os.Vibrator;
import android.provider.DocumentsContract;
import android.provider.OpenableColumns;
import android.util.Log;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowManager;
import android.webkit.ConsoleMessage;
import android.webkit.JavascriptInterface;
import android.webkit.MimeTypeMap;
import android.webkit.PermissionRequest;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import android.widget.TextView;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Màn hình chung của các phần mềm Thạch trên Android: vẽ trang do lõi phục vụ ở 127.0.0.1 và lo những việc chỉ Android làm được. */
public class Khung extends Activity {
    private static final int CHON_TEP = 1, CHON_THU_MUC = 2, XIN_BAO = 3, XIN_LUU = 4, XIN_DOC = 5, XIN_ANH = 6, CHON_TRANG = 7;
    private ValueCallback<Uri[]> choTrang; // ô chọn tệp của trang đang chờ
    private static final Pattern LIEN_KET = Pattern.compile("https?://[^\\s<>\"]+", Pattern.CASE_INSENSITIVE);
    private Loi loi;
    private WebView web;
    private FrameLayout khung;
    private TextView chuLoi;
    private boolean mauSang, daVe, hien;
    private int maChon; private boolean chonNhieu; private List<Uri> dangChon; // lời gọi chọn tệp đang chờ
    private final List<String> cho = new ArrayList<String>(); // liên kết được chia sẻ trước khi lõi sẵn sàng
    private PermissionRequest hoiAnh; // trang đang xin mở máy ảnh để quét mã QR

    @Override
    protected void onCreate(Bundle cu) {
        super.onCreate(cu);
        loi = Loi.cua(this);
        web = new WebView(this);
        web.setBackgroundColor(Color.TRANSPARENT);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        khung = new FrameLayout(this);
        khung.addView(web, new FrameLayout.LayoutParams(-1, -1));
        // Android 15 trở lên vẽ tràn dưới thanh trạng thái và thanh điều hướng: chừa chỗ cho hai thanh này và cho bàn phím.
        khung.setOnApplyWindowInsetsListener(new View.OnApplyWindowInsetsListener() {
            @Override public WindowInsets onApplyWindowInsets(View v, WindowInsets in) {
                if (Build.VERSION.SDK_INT < 35) return v.onApplyWindowInsets(in);
                v.setPadding(in.getSystemWindowInsetLeft(), in.getSystemWindowInsetTop(), in.getSystemWindowInsetRight(), in.getSystemWindowInsetBottom());
                return in.consumeSystemWindowInsets();
            }
        });
        khung.setBackgroundResource(DichVu.id(this, "drawable", "chao")); // biểu tượng ở giữa cho tới khi trang vẽ xong
        setContentView(khung);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setSupportZoom(false);
        s.setTextZoom(100); // cỡ chữ chỉnh trong trang Giao diện
        web.addJavascriptInterface(new Cau(), "ThachAndroid");
        web.setWebViewClient(new Khach());
        web.setWebChromeClient(new Vo());
        if ((getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0) WebView.setWebContentsDebuggingEnabled(true);
        if (Build.VERSION.SDK_INT >= 36) nhanLui();
        if (cu == null) nhanChiaSe(getIntent());
        loi.khung = this;
        if (loi.url() != null) sanSang(); else loi.bat();
        if (Build.VERSION.SDK_INT < 30 && checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED) requestPermissions(new String[] { Manifest.permission.WRITE_EXTERNAL_STORAGE }, XIN_LUU);
    }

    public boolean dangHien() { return hien; }
    @Override protected void onStart() { super.onStart(); hien = true; if (loi.dangLam > 0) DichVu.capNhat(loi); }
    @Override protected void onResume() { super.onResume(); loi.hienLai(); }
    @Override protected void onStop() { hien = false; super.onStop(); }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        nhanChiaSe(i);
        guiLienKet();
    }

    @Override
    protected void onDestroy() {
        if (loi.khung == this) loi.khung = null;
        if (maChon > 0) { loi.loi(maChon, "huy"); maChon = 0; }
        web.destroy();
        if (loi.khung == null && loi.dangLam <= 0 && !loi.giu) loi.tat(); // không còn việc thì cho lõi nghỉ hẳn
        super.onDestroy();
    }

    /** Lõi vừa sẵn sàng (hoặc vừa chạy lại): mở trang. */
    void sanSang() {
        String u = loi.url();
        if (u == null) return;
        if (chuLoi != null) { khung.removeView(chuLoi); chuLoi = null; }
        web.loadUrl(u);
        guiLienKet();
    }

    void hienLoi(String s) {
        if (chuLoi == null) {
            chuLoi = new TextView(this);
            chuLoi.setTextSize(16); chuLoi.setGravity(Gravity.CENTER); chuLoi.setPadding(64, 64, 64, 160); chuLoi.setTextIsSelectable(true);
            khung.addView(chuLoi, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));
        }
        chuLoi.setText(s);
    }

    // ---- liên kết chia sẻ từ ứng dụng khác

    private void nhanChiaSe(Intent i) {
        if (i == null) return;
        String s = null;
        if (Intent.ACTION_SEND.equals(i.getAction())) s = i.getStringExtra(Intent.EXTRA_TEXT);
        else if (Intent.ACTION_VIEW.equals(i.getAction())) {
            Uri u = i.getData();
            if (u != null && ("content".equals(u.getScheme()) || "file".equals(u.getScheme()))) { moTepNgoai(u); i.setAction(Intent.ACTION_MAIN); return; }
            s = i.getDataString();
        }
        if (s == null) return;
        Set<String> l = new LinkedHashSet<String>();
        if (Intent.ACTION_VIEW.equals(i.getAction())) l.add(s);
        else for (Matcher m = LIEN_KET.matcher(s); m.find() && l.size() < 50; ) l.add(m.group().replaceAll("[)\\].,;!?'”’]+$", ""));
        cho.addAll(l);
        i.setAction(Intent.ACTION_MAIN); // xoay màn hình không nhận lại lần nữa
    }

    /** Tệp được "Mở bằng" từ ứng dụng khác: đổi thành đường dẫn cho lõi đọc, không đọc thẳng được thì chép vào vùng tạm. */
    private void moTepNgoai(final Uri u) {
        loi.viec.execute(new Runnable() { @Override public void run() {
            try {
                File f = "file".equals(u.getScheme()) ? new File(u.getPath()) : tep(u);
                // Không cho ứng dụng khác trỏ vào dữ liệu riêng của phần mềm này.
                if ("file".equals(u.getScheme()) && f.getCanonicalPath().startsWith(getDataDir().getCanonicalPath() + "/")) return;
                if (f == null || !f.canRead()) f = chepTam(u);
                final String duong = f.getPath();
                runOnUiThread(new Runnable() { @Override public void run() { cho.add(duong); guiLienKet(); } });
            } catch (IOException | RuntimeException e) { Log.w(Loi.TAG, "mở tệp từ ứng dụng khác", e); }
        } });
    }

    private void guiLienKet() {
        if (cho.isEmpty() || loi.url() == null) return;
        try { loi.goi("app/activate", new JSONObject().put("args", new JSONArray(cho))); cho.clear(); } catch (JSONException e) { Log.e(Loi.TAG, "liên kết", e); }
    }

    // ---- nút Quay lại

    /** Từ Android 16, nút Quay lại không còn gọi onBackPressed mà đi qua OnBackInvokedDispatcher. Dùng phản chiếu để vẫn dựng được bằng bộ API cũ. */
    private void nhanLui() {
        try {
            Class<?> k = Class.forName("android.window.OnBackInvokedCallback"), d = Class.forName("android.window.OnBackInvokedDispatcher");
            Object goi = Proxy.newProxyInstance(k.getClassLoader(), new Class<?>[] { k }, new InvocationHandler() {
                @Override public Object invoke(Object o, Method m, Object[] a) {
                    switch (m.getName()) {
                        case "onBackInvoked": onBackPressed(); return null;
                        case "hashCode": return System.identityHashCode(o);
                        case "equals": return o == a[0];
                        case "toString": return "ThachLui";
                        default: return null;
                    }
                }
            });
            d.getMethod("registerOnBackInvokedCallback", int.class, k).invoke(Activity.class.getMethod("getOnBackInvokedDispatcher").invoke(this), 0, goi);
        } catch (Exception e) { Log.e(Loi.TAG, "không nhận được nút Quay lại: " + e); }
    }

    @Override
    public void onBackPressed() {
        web.evaluateJavascript("!!(window.__lui && window.__lui())", new ValueCallback<String>() {
            @Override public void onReceiveValue(String v) { if (!"true".equals(v)) moveTaskToBack(true); }
        });
    }

    // ---- chọn tệp, chọn thư mục

    void chonTep(int i, boolean nhieu, JSONArray duoi) {
        if (maChon > 0) loi.loi(maChon, "huy");
        maChon = i; chonNhieu = nhieu;
        Set<String> k = new LinkedHashSet<String>();
        for (int n = 0; duoi != null && n < duoi.length(); n++) { String m = MimeTypeMap.getSingleton().getMimeTypeFromExtension(duoi.optString(n).toLowerCase()); if (m != null) k.add(m.startsWith("video/") || m.startsWith("audio/") || m.startsWith("image/") ? m.substring(0, m.indexOf('/')) + "/*" : m); else { k.clear(); break; } }
        Intent n = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType(k.size() == 1 ? k.iterator().next() : "*/*").putExtra(Intent.EXTRA_ALLOW_MULTIPLE, nhieu);
        if (k.size() > 1) n.putExtra(Intent.EXTRA_MIME_TYPES, k.toArray(new String[0]));
        try { startActivityForResult(n, CHON_TEP); } catch (ActivityNotFoundException e) { maChon = 0; loi.loi(i, "khong-co"); }
    }

    void chonThuMuc(int i) {
        if (maChon > 0) loi.loi(maChon, "huy");
        maChon = i;
        try { startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), CHON_THU_MUC); } catch (ActivityNotFoundException e) { maChon = 0; loi.loi(i, "khong-co"); }
    }

    @Override
    protected void onActivityResult(int viec, int kq, Intent d) {
        if (viec == CHON_TRANG) {
            if (choTrang == null) return;
            List<Uri> l = new ArrayList<Uri>();
            if (kq == RESULT_OK && d != null) {
                ClipData c = d.getClipData();
                if (c != null) for (int k = 0; k < c.getItemCount(); k++) l.add(c.getItemAt(k).getUri());
                else if (d.getData() != null) l.add(d.getData());
            }
            choTrang.onReceiveValue(l.isEmpty() ? null : l.toArray(new Uri[0]));
            choTrang = null;
            return;
        }
        final int i = maChon;
        if (i == 0) return;
        if (kq != RESULT_OK || d == null) { maChon = 0; loi.loi(i, "huy"); return; }
        if (viec == CHON_THU_MUC) {
            maChon = 0;
            final File f = duongDan(DocumentsContract.getTreeDocumentId(d.getData()));
            loi.viec.execute(new Runnable() { @Override public void run() { if (f != null && ghiDuoc(f)) loi.dap(i, f.getPath()); else loi.loi(i, "ngoai-vung"); } });
            return;
        }
        dangChon = new ArrayList<Uri>();
        ClipData c = d.getClipData();
        if (c != null) for (int k = 0; k < c.getItemCount(); k++) dangChon.add(c.getItemAt(k).getUri());
        else if (d.getData() != null) dangChon.add(d.getData());
        traTep(true);
    }

    /** Đổi tệp vừa chọn thành đường dẫn cho lõi đọc thẳng. Chưa có quyền thì hỏi một lần; vẫn không đọc thẳng được thì chép vào vùng tạm. */
    private void traTep(final boolean hoiQuyen) {
        final int i = maChon; final List<Uri> l = dangChon;
        loi.viec.execute(new Runnable() { @Override public void run() {
            JSONArray o = new JSONArray(); boolean thieu = false;
            try {
                for (Uri u : l) {
                    File f = tep(u);
                    if (f != null && !f.canRead()) thieu = true;
                    if (thieu && hoiQuyen) break;
                    o.put((f != null && f.canRead() ? f : chepTam(u)).getPath());
                }
                if (thieu && hoiQuyen) {
                    runOnUiThread(new Runnable() { @Override public void run() {
                        requestPermissions(Build.VERSION.SDK_INT >= 33 ? new String[] { "android.permission.READ_MEDIA_VIDEO", "android.permission.READ_MEDIA_AUDIO", "android.permission.READ_MEDIA_IMAGES" } : new String[] { Manifest.permission.READ_EXTERNAL_STORAGE }, XIN_DOC);
                    } });
                    return;
                }
                maChon = 0; loi.dap(i, o);
            } catch (IOException | RuntimeException e) { Log.w(Loi.TAG, "đọc tệp đã chọn", e); maChon = 0; loi.loi(i, "khong-quyen"); }
        } });
    }

    private static File duongDan(String id) { // primary:Download/Phim → /storage/emulated/0/Download/Phim
        int k = id == null ? -1 : id.indexOf(':');
        if (k < 0) return null;
        String o = id.substring(0, k), con = id.substring(k + 1);
        if ("raw".equals(o)) return new File(con);
        if (!"primary".equals(o)) return o.matches("[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}") ? new File("/storage/" + o, con) : null;
        return new File(Environment.getExternalStorageDirectory(), con);
    }

    private static boolean ghiDuoc(File d) {
        File f = new File(d, ".thach-thu");
        try { if (!f.createNewFile() && !f.exists()) return false; return f.delete(); } catch (IOException e) { return false; }
    }

    private File tep(Uri u) {
        String nha = u.getAuthority();
        if (!DocumentsContract.isDocumentUri(this, u)) return null;
        String id = DocumentsContract.getDocumentId(u);
        if ("com.android.externalstorage.documents".equals(nha) || id.startsWith("raw:")) return duongDan(id);
        int k = id.indexOf(':');
        String so = k < 0 ? id : id.substring(k + 1), loai = k < 0 ? "" : id.substring(0, k);
        if (!so.matches("\\d+")) return null;
        Uri b = Uri.parse("content://media/external/" + ("video".equals(loai) ? "video/media" : "audio".equals(loai) ? "audio/media" : "image".equals(loai) ? "images/media" : "file") + "/" + so);
        try (Cursor c = getContentResolver().query(b, new String[] { "_data" }, null, null, null)) { return c != null && c.moveToFirst() && c.getString(0) != null ? new File(c.getString(0)) : null; } catch (RuntimeException e) { return null; }
    }

    private File chepTam(Uri u) throws IOException {
        String ten = "tệp";
        try (Cursor c = getContentResolver().query(u, new String[] { OpenableColumns.DISPLAY_NAME }, null, null, null)) { if (c != null && c.moveToFirst() && c.getString(0) != null) ten = c.getString(0).replaceAll("[/\\\\]", "_"); }
        File d = new File(getCacheDir(), "da-chon/" + System.nanoTime()); d.mkdirs();
        File f = new File(d, ten);
        try (InputStream v = getContentResolver().openInputStream(u); OutputStream o = new FileOutputStream(f)) {
            if (v == null) throw new IOException("không mở được");
            byte[] b = new byte[1 << 18];
            for (int n; (n = v.read(b)) > 0; ) o.write(b, 0, n);
        }
        return f;
    }

    @Override
    public void onRequestPermissionsResult(int viec, String[] q, int[] kq) {
        if (viec == XIN_DOC && maChon > 0) traTep(false);
        if (viec == XIN_BAO && loi.dangLam > 0) DichVu.capNhat(loi);
        if (viec == XIN_ANH && hoiAnh != null) { if (kq.length > 0 && kq[0] == PackageManager.PERMISSION_GRANTED) hoiAnh.grant(new String[] { PermissionRequest.RESOURCE_VIDEO_CAPTURE }); else hoiAnh.deny(); hoiAnh = null; }
    }

    void toanManHinh(boolean bat) {
        getWindow().getDecorView().setSystemUiVisibility(bat ? View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY : nutToi());
        setRequestedOrientation(bat ? ActivityInfo.SCREEN_ORIENTATION_SENSOR : ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
    }

    private int nutToi() { return mauSang ? View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | (Build.VERSION.SDK_INT >= 26 ? 0x10 : 0) : 0; } // 0x10: nút điều hướng màu tối

    private class Khach extends WebViewClient {
        @Override
        public boolean shouldOverrideUrlLoading(WebView w, String u) {
            if (u.startsWith("http://127.0.0.1:")) return false;
            if (u.startsWith("http")) try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(u))); } catch (ActivityNotFoundException e) { Log.w(Loi.TAG, "không có trình duyệt"); }
            return true;
        }

        // Không ghi @Override để dựng được bằng bộ API 23; Android 8 trở lên vẫn gọi tới.
        public boolean onRenderProcessGone(WebView w, RenderProcessGoneDetail d) { recreate(); return true; }
    }

    private class Vo extends WebChromeClient {
        private View phim; private CustomViewCallback xong;
        /** Ô chọn tệp (input type=file) trong trang. */
        @Override public boolean onShowFileChooser(WebView w, ValueCallback<Uri[]> xong, FileChooserParams p) {
            if (choTrang != null) choTrang.onReceiveValue(null);
            choTrang = xong;
            Set<String> k = new LinkedHashSet<String>();
            for (String a : p.getAcceptTypes()) for (String x : a.split(",")) {
                x = x.trim().toLowerCase();
                if (x.startsWith(".")) x = MimeTypeMap.getSingleton().getMimeTypeFromExtension(x.substring(1));
                if (x == null) { k.add("*/*"); continue; }
                if (x.length() > 0) k.add(x);
            }
            Intent n = new Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE).setType(k.size() == 1 ? k.iterator().next() : "*/*")
                .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, p.getMode() == FileChooserParams.MODE_OPEN_MULTIPLE);
            if (k.size() > 1 && !k.contains("*/*")) n.putExtra(Intent.EXTRA_MIME_TYPES, k.toArray(new String[0]));
            try { startActivityForResult(Intent.createChooser(n, "Chọn tệp"), CHON_TRANG); }
            catch (ActivityNotFoundException e) { choTrang = null; return false; }
            return true;
        }
        @Override public Bitmap getDefaultVideoPoster() { return Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888); }
        @Override public boolean onConsoleMessage(ConsoleMessage m) { Log.println(m.messageLevel() == ConsoleMessage.MessageLevel.ERROR ? Log.ERROR : Log.INFO, "ThachWeb", m.message() + " (" + m.sourceId() + ":" + m.lineNumber() + ")"); return true; }
        /** Chỉ trang của chính phần mềm được mở máy ảnh, và chỉ máy ảnh, không bao giờ mở micro. */
        @Override public void onPermissionRequest(final PermissionRequest r) {
            runOnUiThread(new Runnable() { @Override public void run() {
                boolean anh = false; for (String s : r.getResources()) anh |= PermissionRequest.RESOURCE_VIDEO_CAPTURE.equals(s);
                if (!anh || !"127.0.0.1".equals(r.getOrigin().getHost())) { r.deny(); return; }
                if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) { r.grant(new String[] { PermissionRequest.RESOURCE_VIDEO_CAPTURE }); return; }
                if (hoiAnh != null) hoiAnh.deny();
                hoiAnh = r; requestPermissions(new String[] { Manifest.permission.CAMERA }, XIN_ANH);
            } });
        }
        @Override public void onShowCustomView(View v, CustomViewCallback c) { if (phim != null) onHideCustomView(); phim = v; xong = c; khung.addView(v, new FrameLayout.LayoutParams(-1, -1)); toanManHinh(true); }
        @Override public void onHideCustomView() { if (phim == null) return; khung.removeView(phim); phim = null; toanManHinh(false); xong.onCustomViewHidden(); }
    }

    private class Cau {
        /** Thanh trạng thái cùng màu với trang. */
        @JavascriptInterface
        public void mau(final String nen, final boolean sang) {
            runOnUiThread(new Runnable() { @Override public void run() {
                try {
                    final int c = Color.parseColor(nen.trim()); mauSang = sang;
                    getWindow().setStatusBarColor(c); getWindow().setNavigationBarColor(sang && Build.VERSION.SDK_INT < 26 ? 0xFF12060A : c);
                    if (daVe) { web.setBackgroundColor(c); khung.setBackgroundColor(c); }
                    else web.postVisualStateCallback(1, new WebView.VisualStateCallback() { @Override public void onComplete(long n) { daVe = true; web.setBackgroundColor(c); khung.setBackgroundColor(c); } });
                    getWindow().getDecorView().setSystemUiVisibility(nutToi());
                } catch (IllegalArgumentException e) { Log.w(Loi.TAG, "màu lạ " + nen); }
            } });
        }

        /** Giữ màn hình sáng, dùng khi đang xem máy khác. */
        @JavascriptInterface
        public void giuSang(final boolean bat) { runOnUiThread(new Runnable() { @Override public void run() { if (bat) getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); } }); }

        /** In trang đang xem (window.print không chạy trong WebView). */
        @JavascriptInterface
        public void in() {
            runOnUiThread(new Runnable() { @Override public void run() {
                android.print.PrintManager m = (android.print.PrintManager) getSystemService(PRINT_SERVICE);
                if (m != null) m.print("Thach", web.createPrintDocumentAdapter("Thach"), null);
            } });
        }

        @JavascriptInterface
        public void rung(int ms) { Vibrator v = (Vibrator) getSystemService(VIBRATOR_SERVICE); if (v != null) v.vibrate(Math.min(ms, 200)); }

        /** Xin quyền hiện thông báo đúng lúc người dùng bắt đầu tải tệp đầu tiên, không hỏi ngay khi mở. */
        @JavascriptInterface
        public void xinThongBao() {
            runOnUiThread(new Runnable() { @Override public void run() {
                if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission("android.permission.POST_NOTIFICATIONS") != PackageManager.PERMISSION_GRANTED) requestPermissions(new String[] { "android.permission.POST_NOTIFICATIONS" }, XIN_BAO);
            } });
        }
    }
}
