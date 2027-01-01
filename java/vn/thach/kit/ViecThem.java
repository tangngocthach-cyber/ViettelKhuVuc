package vn.thach.kit;

/** Việc riêng của từng phần mềm trên Android. Lớp thực hiện phải tên là Them, nằm trong gói của ứng dụng; không có thì thôi. */
public interface ViecThem {
    /** Làm một việc lõi nhờ, trả false nếu không biết việc này. Có thể được gọi từ luồng đọc của lõi. */
    boolean lam(Loi l, int i, String viec, Object d);

    /** Lõi vừa sẵn sàng hoặc vừa dừng. */
    void loiDoi(Loi l, boolean chay);

    /** Màn hình vừa hiện lại, có thể người dùng vừa đổi quyền trong Cài đặt của Android. */
    void hienLai(Loi l);
}
