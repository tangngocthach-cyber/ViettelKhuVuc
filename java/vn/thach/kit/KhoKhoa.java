package vn.thach.kit;

import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import java.security.GeneralSecurityException;
import java.io.IOException;
import java.security.KeyStore;
import java.util.Arrays;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** Gói khóa bằng AES-GCM với khóa nằm trong Android Keystore, không lấy ra khỏi máy được. */
final class KhoKhoa {
    private static final String TEN = "thach-kho";

    private static synchronized SecretKey khoa() throws GeneralSecurityException, IOException {
        KeyStore k = KeyStore.getInstance("AndroidKeyStore");
        k.load(null);
        SecretKey s = (SecretKey) k.getKey(TEN, null);
        if (s != null) return s;
        KeyGenerator g = KeyGenerator.getInstance("AES", "AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder(TEN, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT).setKeySize(256).setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return g.generateKey();
    }

    static byte[] boc(byte[] b) throws GeneralSecurityException, IOException {
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.ENCRYPT_MODE, khoa());
        byte[] iv = c.getIV(), m = c.doFinal(b), o = Arrays.copyOf(iv, iv.length + m.length); // 12 byte đầu là số dùng một lần
        System.arraycopy(m, 0, o, iv.length, m.length);
        return o;
    }

    static byte[] mo(byte[] b) throws GeneralSecurityException, IOException {
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.DECRYPT_MODE, khoa(), new GCMParameterSpec(128, b, 0, 12));
        return c.doFinal(b, 12, b.length - 12);
    }

    private KhoKhoa() { }
}
