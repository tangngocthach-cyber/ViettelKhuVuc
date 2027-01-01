package vn.thach.kit;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.MatrixCursor;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import android.provider.OpenableColumns;
import android.webkit.MimeTypeMap;
import java.io.File;
import java.io.FileNotFoundException;

/** Cho ứng dụng khác đọc đúng tệp người dùng vừa bấm Mở hoặc Chia sẻ. Không ứng dụng nào tự hỏi được nơi này. */
public class TepChiaSe extends ContentProvider {
    static Uri uri(Context c, File f) { return new Uri.Builder().scheme("content").authority(c.getPackageName() + ".tep").appendPath(f.getName()).appendQueryParameter("p", f.getPath()).build(); }

    static String kieu(String ten) {
        int i = ten.lastIndexOf('.');
        String k = i < 0 ? null : MimeTypeMap.getSingleton().getMimeTypeFromExtension(ten.substring(i + 1).toLowerCase());
        if (k == null && i >= 0) switch (ten.substring(i + 1).toLowerCase()) {
            case "mkv": return "video/x-matroska";
            case "opus": return "audio/ogg";
            case "srt": return "application/x-subrip";
        }
        return k == null ? "application/octet-stream" : k;
    }

    private static File tep(Uri u) throws FileNotFoundException {
        String p = u.getQueryParameter("p");
        File f = p == null ? null : new File(p);
        if (f == null || !f.isFile()) throw new FileNotFoundException("không còn tệp");
        return f;
    }

    @Override public boolean onCreate() { return true; }
    @Override public String getType(Uri u) { return kieu(String.valueOf(u.getLastPathSegment())); }

    @Override
    public ParcelFileDescriptor openFile(Uri u, String cach) throws FileNotFoundException {
        if (!"r".equals(cach)) throw new FileNotFoundException("chỉ cho đọc");
        return ParcelFileDescriptor.open(tep(u), ParcelFileDescriptor.MODE_READ_ONLY);
    }

    @Override
    public Cursor query(Uri u, String[] cot, String s, String[] a, String t) {
        if (cot == null) cot = new String[] { OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE };
        MatrixCursor m = new MatrixCursor(cot, 1);
        Object[] v = new Object[cot.length];
        try {
            File f = tep(u);
            for (int i = 0; i < cot.length; i++) v[i] = OpenableColumns.DISPLAY_NAME.equals(cot[i]) ? f.getName() : OpenableColumns.SIZE.equals(cot[i]) ? (Object) f.length() : null;
            m.addRow(v);
        } catch (FileNotFoundException e) { /* bảng rỗng: tệp đã bị xóa */ }
        return m;
    }

    @Override public Uri insert(Uri u, ContentValues v) { throw new UnsupportedOperationException(); }
    @Override public int delete(Uri u, String s, String[] a) { throw new UnsupportedOperationException(); }
    @Override public int update(Uri u, ContentValues v, String s, String[] a) { throw new UnsupportedOperationException(); }
}
