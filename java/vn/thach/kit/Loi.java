package vn.thach.kit;

import android.app.DownloadManager;
import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.content.res.Configuration;
import android.media.MediaScannerConnection;
import android.net.ConnectivityManager;
import android.net.LinkProperties;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.os.Handler;
import android.os.Looper;
import android.util.Base64;
import android.util.Log;
import java.io.BufferedReader;
import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.InetAddress;
import java.net.URL;
import java.util.Map;
import java.util.TimeZone;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Lõi của phần mềm: tiến trình viết bằng Go, nằm sẵn trong ứng dụng (libloi.so). Ứng dụng chỉ vẽ trang và lo phần của Android.
 * Hai bên nói chuyện bằng từng dòng JSON qua đầu vào và đầu ra chuẩn, xem kit/window_android.go.
 */
public final class Loi {
    static final String TAG = "ThachLoi";
    private static Loi mot;

    public static synchronized Loi cua(Context c) {
        if (mot == null) mot = new Loi(c.getApplicationContext());
        return mot;
    }

    public final Context c;
    public final Handler chinh = new Handler(Looper.getMainLooper());
    public final ExecutorService viec = Executors.newCachedThreadPool();
    public volatile Khung khung;     // màn hình đang mở; null khi chỉ chạy nền
    public volatile boolean giu;     // phần riêng của phần mềm đang cần lõi, không tắt khi màn hình đóng
    volatile int dangChay, dangLam; // số việc đang chạy; số việc đang chạy hoặc đang đợi mạng
    volatile int phan = -1;
    volatile String dongTienDo = "";
    private volatile String url, goc, ma;
    private Process p;
    private OutputStream vao;
    private boolean choTat;
    private int lanHong;
    private long lucHong;
    private int soChep, soThongBao = 10;
    private JSONObject mang = new JSONObject();
    private ViecThem them;

    private Loi(Context c) {
        this.c = c;
        try { them = (ViecThem) Class.forName(c.getPackageName() + ".Them").newInstance(); } catch (ClassNotFoundException e) { /* phần mềm này không có việc riêng */ } catch (ReflectiveOperationException e) { Log.e(TAG, "phần riêng", e); }
        theoMang();
        final ClipboardManager k = (ClipboardManager) c.getSystemService(Context.CLIPBOARD_SERVICE);
        if (k != null) k.addPrimaryClipChangedListener(new ClipboardManager.OnPrimaryClipChangedListener() { @Override public void onPrimaryClipChanged() { soChep++; } });
    }

    void hienLai() { if (them != null) them.hienLai(this); }

    /** Địa chỉ mở trang, null khi lõi chưa sẵn sàng. */
    String url() { return url; }

    private static boolean song(Process p) {
        if (p == null) return false;
        try { p.exitValue(); return false; } catch (IllegalThreadStateException e) { return true; }
    }

    public synchronized void bat() {
        if (song(p) && !choTat) return;
        choTat = false; url = null;
        File du = new File(c.getFilesDir(), "du-lieu"), tam = new File(c.getCacheDir(), "tam");
        du.mkdirs(); tam.mkdirs();
        String thuVien = c.getApplicationInfo().nativeLibraryDir;
        ProcessBuilder b = new ProcessBuilder(thuVien + "/libloi.so").directory(du);
        Map<String, String> e = b.environment();
        e.put("THACH_DATA", du.getPath());
        e.put("HOME", c.getFilesDir().getPath());
        e.put("TMPDIR", tam.getPath());
        e.put("THACH_LIB", thuVien);
        e.put("THACH_TAI_VE", Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS).getPath());
        e.put("THACH_HE", "Android " + Build.VERSION.RELEASE);
        e.put("THACH_TEN", tenMay());
        TimeZone z = TimeZone.getDefault();
        e.put("THACH_MUI_GIO", z.getID());
        e.put("THACH_LECH_GIO", String.valueOf(z.getOffset(System.currentTimeMillis()) / 1000));
        e.put("THACH_TOI", (c.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES ? "1" : "0");
        synchronized (this) { e.put("THACH_MANG", mang.toString()); }
        e.put("SSL_CERT_DIR", (new File("/apex/com.android.conscrypt/cacerts").isDirectory() ? "/apex/com.android.conscrypt/cacerts:" : "") + "/system/etc/security/cacerts");
        try {
            final Process q = p = b.start();
            vao = q.getOutputStream();
            chay("loi-ra", new Runnable() { @Override public void run() { docRa(q); } });
            chay("loi-nhat-ky", new Runnable() { @Override public void run() { docLoi(q); } });
        } catch (IOException x) {
            Log.e(TAG, "không chạy được lõi", x);
            baoHong(thongDiep("loi_khoi_dong", "Không mở được phần xử lý."));
        }
    }

    private static void chay(String ten, Runnable r) { Thread t = new Thread(r, ten); t.setDaemon(true); t.start(); }

    /** Cho lõi lưu mọi thứ rồi thoát. Lõi thoát hẳn khi đầu vào chuẩn đóng. */
    synchronized void tat() {
        if (!song(p) || choTat) return;
        choTat = true; url = null;
        final Process q = p; final OutputStream o = vao;
        viec.execute(new Runnable() { @Override public void run() {
            try { o.close(); } catch (IOException x) { /* lõi đã đóng trước */ }
            long han = System.currentTimeMillis() + 15000;
            while (song(q) && System.currentTimeMillis() < han) try { Thread.sleep(100); } catch (InterruptedException x) { break; }
            if (song(q)) { Log.w(TAG, "lõi không thoát kịp, buộc dừng"); q.destroy(); }
        } });
    }

    private void docRa(Process q) {
        try (BufferedReader r = new BufferedReader(new InputStreamReader(q.getInputStream(), "UTF-8"), 65536)) {
            for (String d; (d = r.readLine()) != null; ) {
                try { xuLy(new JSONObject(d)); } catch (JSONException x) { Log.w(TAG, "dòng lạ từ lõi: " + d); }
            }
        } catch (IOException x) { Log.i(TAG, "đầu ra của lõi đóng: " + x.getMessage()); }
        int k = -1;
        try { k = q.waitFor(); } catch (InterruptedException x) { /* đang thoát */ }
        Log.i(TAG, "lõi đã thoát, mã " + k);
        synchronized (this) {
            if (q != p) return;
            url = null;
            if (them != null) them.loiDoi(this, false);
            if (choTat) { p = null; dangLam = dangChay = 0; chinh.post(new Runnable() { @Override public void run() { DichVu.capNhat(Loi.this); if (khung != null) bat(); } }); return; } // người dùng mở lại đúng lúc lõi đang thoát
            long gio = System.currentTimeMillis();
            if (gio - lucHong > 60000) lanHong = 0;
            lucHong = gio;
            if (++lanHong <= 3) { bat(); return; }
        }
        baoHong(thongDiep("loi_dung_lien_tiep", "Phần xử lý dừng nhiều lần. Hãy mở lại ứng dụng."));
    }

    private static void docLoi(Process q) {
        try (BufferedReader r = new BufferedReader(new InputStreamReader(q.getErrorStream(), "UTF-8"))) {
            for (String d; (d = r.readLine()) != null; ) Log.w(TAG, d);
        } catch (IOException x) { /* lõi đã thoát */ }
    }

    private String thongDiep(String name, String fallback) {
        int id = DichVu.id(c, "string", name);
        return id == 0 ? fallback : DichVu.ngon(c).getString(id);
    }

    private void baoHong(final String s) { chinh.post(new Runnable() { @Override public void run() { if (khung != null) khung.hienLoi(s); } }); }

    private synchronized void gui(JSONObject t) {
        if (vao == null) return;
        try { vao.write((t.toString() + "\n").getBytes("UTF-8")); vao.flush(); } catch (IOException x) { Log.i(TAG, "không gửi được cho lõi: " + x.getMessage()); }
    }

    /** Báo cho lõi một tin riêng, lõi nhận bằng kit.Nghe. */
    public void bao(String l, Object d) { try { gui(new JSONObject().put("l", l).put("d", d == null ? JSONObject.NULL : d)); } catch (JSONException x) { Log.e(TAG, "báo", x); } }
    public void dap(int i, Object d) { if (i > 0) try { gui(new JSONObject().put("i", i).put("d", d == null ? JSONObject.NULL : d)); } catch (JSONException x) { Log.e(TAG, "đáp", x); } }
    public void loi(int i, String s) { if (i > 0) try { gui(new JSONObject().put("i", i).put("loi", s)); } catch (JSONException x) { Log.e(TAG, "đáp", x); } }

    private void xuLy(JSONObject t) {
        final int i = t.optInt("i"); final String l = t.optString("l"); final Object d = t.opt("d");
        final JSONObject o = d instanceof JSONObject ? (JSONObject) d : new JSONObject();
        switch (l) {
            case "san-sang":
                goc = o.optString("base"); ma = o.optString("token"); url = o.optString("url");
                if (them != null) them.loiDoi(this, true);
                chinh.post(new Runnable() { @Override public void run() { if (khung != null) khung.sanSang(); } });
                return;
            case "tien-do":
                dangChay = o.optInt("chay"); dangLam = dangChay + o.optInt("doi"); phan = o.optInt("phan", -1); dongTienDo = o.optString("chu");
                chinh.post(new Runnable() { @Override public void run() { DichVu.capNhat(Loi.this); } });
                return;
            case "ngon": c.getSharedPreferences("kit", Context.MODE_PRIVATE).edit().putString("ngon", "en".equals(d) ? "en" : "vi").apply(); return;
            case "thong-bao": thongBao(o.optString("ten"), o.optString("chu"), o.optString("kenh", "tin")); return;
            case "tep-moi": MediaScannerConnection.scanFile(c, new String[] { String.valueOf(d) }, null, null); return;
            case "chep-so": dap(i, soChep); return;
            case "khoa-boc": case "khoa-mo":
                viec.execute(new Runnable() { @Override public void run() {
                    try { byte[] b = Base64.decode(String.valueOf(d), Base64.NO_WRAP); dap(i, Base64.encodeToString("khoa-boc".equals(l) ? KhoKhoa.boc(b) : KhoKhoa.mo(b), Base64.NO_WRAP)); }
                    catch (Exception x) { Log.w(TAG, "kho khóa: " + x); loi(i, "Android Keystore không dùng được"); }
                } });
                return;
        }
        if (them != null && them.lam(this, i, l, d)) return;
        chinh.post(new Runnable() { @Override public void run() {
            Khung k = khung;
            switch (l) {
                case "mo": moNgoai(i, String.valueOf(d)); break;
                case "chia-se": chiaSe(i, String.valueOf(d)); break;
                case "chep-ghi": ((ClipboardManager) c.getSystemService(Context.CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("", String.valueOf(d))); dap(i, true); break;
                case "chep-doc": dap(i, chep()); break;
                case "chon-tep": if (k == null) loi(i, "dang-nen"); else k.chonTep(i, o.optBoolean("nhieu"), o.optJSONArray("duoi")); break;
                case "chon-thu-muc": if (k == null) loi(i, "dang-nen"); else k.chonThuMuc(i); break;
                case "toan-man-hinh": if (k != null) k.toanManHinh(Boolean.TRUE.equals(d)); break;
                case "nen-toi": case "len-truoc": break; // trang tự báo màu; Android không cho ứng dụng tự nhảy lên trước
                default: Log.w(TAG, "việc lạ: " + l); loi(i, "không rõ");
            }
        } });
    }

    private String chep() {
        try {
            ClipData x = ((ClipboardManager) c.getSystemService(Context.CLIPBOARD_SERVICE)).getPrimaryClip();
            CharSequence s = x == null || x.getItemCount() == 0 ? null : x.getItemAt(0).coerceToText(c);
            return s == null ? "" : s.toString();
        } catch (RuntimeException e) { return ""; }
    }

    private void khoiDong(int i, Intent n) {
        n.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        try { (khung != null ? khung : c).startActivity(n); dap(i, true); } catch (ActivityNotFoundException | SecurityException e) { Log.w(TAG, "không mở được: " + e); loi(i, "khong-co"); }
    }

    private void moNgoai(int i, String s) {
        if (s.startsWith("http://") || s.startsWith("https://")) { khoiDong(i, new Intent(Intent.ACTION_VIEW, Uri.parse(s))); return; }
        File f = new File(s);
        if (f.isDirectory()) { khoiDong(i, new Intent(DownloadManager.ACTION_VIEW_DOWNLOADS)); return; }
        khoiDong(i, new Intent(Intent.ACTION_VIEW).setDataAndType(TepChiaSe.uri(c, f), TepChiaSe.kieu(f.getName())).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION));
    }

    private void chiaSe(int i, String s) {
        File f = new File(s); Uri u = TepChiaSe.uri(c, f);
        Intent n = new Intent(Intent.ACTION_SEND).setType(TepChiaSe.kieu(f.getName())).putExtra(Intent.EXTRA_STREAM, u).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        n.setClipData(ClipData.newUri(c.getContentResolver(), f.getName(), u));
        khoiDong(i, Intent.createChooser(n, null).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION));
    }

    /** Gọi một lệnh của lõi từ phía ứng dụng. */
    public void goi(final String duong, final JSONObject than) {
        final String g = goc, m = ma;
        if (g == null || m == null) return;
        viec.execute(new Runnable() { @Override public void run() {
            HttpURLConnection h = null;
            try {
                h = (HttpURLConnection) new URL(g + "/api/" + duong).openConnection(java.net.Proxy.NO_PROXY);
                h.setConnectTimeout(3000); h.setReadTimeout(8000); h.setRequestMethod("POST"); h.setDoOutput(true);
                h.setRequestProperty("Authorization", "Bearer " + m); h.setRequestProperty("Content-Type", "application/json");
                try (OutputStream o = h.getOutputStream()) { o.write(than.toString().getBytes("UTF-8")); }
                int k = h.getResponseCode();
                try (InputStream v = k < 400 ? h.getInputStream() : h.getErrorStream()) { while (v != null && v.read() >= 0) { /* đọc hết để giữ kết nối */ } }
                if (k != 200) Log.w(TAG, duong + ": mã " + k);
            } catch (IOException x) { Log.w(TAG, duong + ": " + x); } finally { if (h != null) h.disconnect(); }
        } });
    }

    static String tenMay() {
        String h = Build.MANUFACTURER == null ? "" : Build.MANUFACTURER, m = Build.MODEL == null ? "Android" : Build.MODEL;
        if (h.isEmpty() || m.toLowerCase().startsWith(h.toLowerCase())) return m;
        return h.substring(0, 1).toUpperCase() + h.substring(1) + " " + m;
    }

    public PendingIntent moUngDung() {
        Intent n = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        return PendingIntent.getActivity(c, 0, n, PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0));
    }

    private void thongBao(String ten, String chu, String kenh) {
        if (khung != null && khung.dangHien() && !ten.isEmpty()) return; // đang nhìn màn hình thì trang đã báo rồi
        NotificationManager q = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
        if ("goi".equals(kenh)) {
            if (ten.isEmpty()) { q.cancel(8); return; }
            try { q.notify(8, DichVu.khung(c, kenh).setContentTitle(ten).setContentText(chu).setCategory(Notification.CATEGORY_CALL).setPriority(Notification.PRIORITY_HIGH).setAutoCancel(true).setContentIntent(moUngDung()).build()); } catch (SecurityException e) { Log.i(TAG, "chưa có quyền thông báo"); }
            return;
        }
        // Các thông báo xong việc gom vào một nhóm riêng, không lẫn với thông báo tiến độ: nút Tạm dừng luôn ở ngay đó.
        Notification n = DichVu.khung(c, "tin").setContentTitle(ten).setContentText(chu).setAutoCancel(true).setContentIntent(moUngDung()).setGroup("xong").build();
        Notification.Builder t = DichVu.khung(c, "tin").setContentTitle(c.getText(DichVu.id(c, "string", "ten"))).setAutoCancel(true).setContentIntent(moUngDung()).setGroup("xong").setGroupSummary(true);
        if (Build.VERSION.SDK_INT >= 26) try { Notification.Builder.class.getMethod("setGroupAlertBehavior", int.class).invoke(t, 2); } catch (Exception e) { Log.i(TAG, "nhóm thông báo", e); }
        try { q.notify(soThongBao = soThongBao >= 30 ? 10 : soThongBao + 1, n); q.notify(9, t.build()); } catch (SecurityException e) { Log.i(TAG, "chưa có quyền thông báo"); }
    }

    // ---- tình trạng mạng

    private void theoMang() {
        final ConnectivityManager q = (ConnectivityManager) c.getSystemService(Context.CONNECTIVITY_SERVICE);
        if (q == null) return;
        Network n = q.getActiveNetwork();
        docMang(n == null ? null : q.getNetworkCapabilities(n), n == null ? null : q.getLinkProperties(n));
        ConnectivityManager.NetworkCallback b = new ConnectivityManager.NetworkCallback() {
            private NetworkCapabilities k; private LinkProperties l;
            @Override public void onCapabilitiesChanged(Network n, NetworkCapabilities x) { k = x; docMang(k, l != null ? l : q.getLinkProperties(n)); }
            @Override public void onLinkPropertiesChanged(Network n, LinkProperties x) { l = x; docMang(k != null ? k : q.getNetworkCapabilities(n), l); }
            @Override public void onLost(Network n) { k = null; l = null; docMang(null, null); }
        };
        // registerDefaultNetworkCallback có từ Android 7; gọi qua phản chiếu để dựng được bằng bộ API cũ.
        try { ConnectivityManager.class.getMethod("registerDefaultNetworkCallback", ConnectivityManager.NetworkCallback.class).invoke(q, b); } catch (Exception e) { Log.e(TAG, "không theo dõi được mạng", e); }
    }

    private synchronized void docMang(NetworkCapabilities k, LinkProperties l) {
        try {
            JSONArray ds = new JSONArray();
            if (l != null) for (InetAddress a : l.getDnsServers()) ds.put(a.getHostAddress());
            boolean co = k != null && k.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET);
            JSONObject m = new JSONObject().put("co", co).put("wifi", co && (k.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) || k.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET))).put("dns", ds);
            if (m.toString().equals(mang.toString())) return;
            mang = m;
            Log.i(TAG, "mạng: " + m);
            if (song(p) && !choTat) gui(new JSONObject().put("l", "mang").put("d", m));
        } catch (JSONException e) { Log.e(TAG, "mạng", e); }
    }
}
