package vn.thach.kit;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.os.Build;
import android.os.IBinder;
import android.os.PowerManager;
import android.util.Log;
import org.json.JSONException;
import org.json.JSONObject;

/** Giữ ứng dụng chạy khi người dùng chuyển sang việc khác. Chỉ bật khi đang có việc, kèm thông báo có nút Tạm dừng; hết việc là tắt. */
public class DichVu extends Service {
    static final int SO = 1;
    private static final String DUNG = "vn.thach.kit.DUNG";
    private static DichVu dang;
    private PowerManager.WakeLock thuc; // giữ máy không ngủ khi đang tải lúc tắt màn hình; đang đợi mạng thì nhả ra

    /** Dựng thông báo. Android 8 trở lên cần kênh; gọi qua phản chiếu để dựng được bằng bộ API cũ. */
    public static Notification.Builder khung(Context c, String kenh) {
        Notification.Builder b = null;
        if (Build.VERSION.SDK_INT >= 26) try {
            NotificationManager q = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
            Class<?> k = Class.forName("android.app.NotificationChannel");
            // "nen" im lặng, "tin" có tiếng, "goi" hiện nổi lên đầu màn hình vì cần trả lời ngay.
            Object o = k.getConstructor(String.class, CharSequence.class, int.class).newInstance(kenh, ngon(c).getText(id(c, "string", "kenh_" + kenh)), "nen".equals(kenh) ? 2 : "goi".equals(kenh) ? 4 : 3);
            NotificationManager.class.getMethod("createNotificationChannel", k).invoke(q, o);
            b = Notification.Builder.class.getConstructor(Context.class, String.class).newInstance(c, kenh);
        } catch (Exception e) { Log.e(Loi.TAG, "kênh thông báo", e); }
        if (b == null) b = new Notification.Builder(c);
        return b.setSmallIcon(id(c, "drawable", "tin")).setShowWhen(false);
    }

    /** Ngữ cảnh lấy chữ theo ngôn ngữ chọn trong ứng dụng, không theo ngôn ngữ của điện thoại. */
    public static Context ngon(Context c) {
        android.content.res.Configuration k = new android.content.res.Configuration(c.getResources().getConfiguration());
        k.setLocale(new java.util.Locale(c.getSharedPreferences("kit", Context.MODE_PRIVATE).getString("ngon", "vi")));
        return c.createConfigurationContext(k);
    }

    public static int id(Context c, String loai, String ten) { return c.getResources().getIdentifier(ten, loai, c.getPackageName()); }

    /** Bật, sửa hoặc tắt theo số việc lõi vừa báo. Chạy trên luồng chính. */
    static void capNhat(Loi l) {
        if (l.dangLam > 0) {
            if (dang != null) { dang.giuMay(l.dangChay > 0); ((NotificationManager) l.c.getSystemService(Context.NOTIFICATION_SERVICE)).notify(SO, dang.thongBao(l)); return; }
            Intent n = new Intent(l.c, DichVu.class);
            try { if (Build.VERSION.SDK_INT >= 26) Context.class.getMethod("startForegroundService", Intent.class).invoke(l.c, n); else l.c.startService(n); }
            catch (Exception e) { Log.w(Loi.TAG, "chưa bật được phần chạy nền: " + (e.getCause() == null ? e : e.getCause())); }
        } else if (dang != null) dang.stopSelf();
        else if (l.khung == null && !l.giu) l.tat(); // không còn màn hình, không còn việc
    }

    private Notification thongBao(Loi l) {
        Intent d = new Intent(this, DichVu.class).setAction(DUNG);
        PendingIntent p = PendingIntent.getService(this, 1, d, PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 23 ? PendingIntent.FLAG_IMMUTABLE : 0));
        Notification.Builder b = khung(this, "nen").setContentTitle(getText(id(this, "string", "ten"))).setContentText(l.dongTienDo).setOngoing(true).setOnlyAlertOnce(true).setContentIntent(l.moUngDung()).setGroup("tai");
        if (l.phan >= 0) b.setProgress(100, l.phan, false); else if (l.phan == -1) b.setProgress(100, 0, true); // -2: việc không có phần trăm
        b.addAction(new Notification.Action.Builder(id(this, "drawable", "tin"), ngon(this).getText(id(this, "string", "tam_dung")), p).build());
        return b.build();
    }

    @Override
    public int onStartCommand(Intent n, int co, int so) {
        Loi l = Loi.cua(this);
        dang = this;
        startForeground(SO, thongBao(l));
        giuMay(l.dangChay > 0);
        if (n != null && DUNG.equals(n.getAction())) try { l.goi("act", new JSONObject().put("op", "dung").put("ids", new org.json.JSONArray()).put("val", 0)); } catch (JSONException e) { Log.e(Loi.TAG, "dừng", e); }
        if (l.dangLam <= 0) stopSelf();
        return START_NOT_STICKY;
    }

    private void giuMay(boolean bat) {
        if (thuc == null) { thuc = ((PowerManager) getSystemService(Context.POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "thach:tai"); thuc.setReferenceCounted(false); }
        if (bat && !thuc.isHeld()) thuc.acquire(6 * 3600 * 1000L); else if (!bat && thuc.isHeld()) thuc.release();
    }

    // Android 15 giới hạn thời gian chạy nền mỗi ngày: hết giờ thì dừng gọn, phần đã tải còn nguyên. Không ghi @Override để dựng được bằng bộ API cũ.
    public void onTimeout(int so, int loai) { Log.w(Loi.TAG, "Android hết giờ cho chạy nền"); stopSelf(); }

    @Override
    public void onDestroy() {
        dang = null;
        giuMay(false);
        stopForeground(true);
        Loi l = Loi.cua(this);
        if (l.khung == null) l.tat();
        super.onDestroy();
    }

    @Override public IBinder onBind(Intent n) { return null; }
}
