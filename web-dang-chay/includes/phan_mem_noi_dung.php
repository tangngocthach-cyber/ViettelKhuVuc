<?php
/**
 * Nội dung giới thiệu của Trung tâm phần mềm. Sửa chữ ở đây; phiên bản và tệp tải quản lý ở trang Admin.
 * Điều kiện ở cuối một mục: chỉ hiện khi bản đang phát hành thỏa. 'android' là có bộ cài cho hệ đó, '>=1.0.0-beta.3' và '<1.0.0-beta.3' là theo số phiên bản.
 */
return [
    'thachlink' => [
        'ten' => 'ThachLink Pro', 'cau' => 'Xem và điều khiển máy tính từ xa',
        'mo_ta' => 'Vào máy cơ quan từ nhà, hỗ trợ đồng nghiệp ở điểm bán, lấy tệp để quên trên máy khác. Màn hình, phím và tệp được mã hóa giữa hai máy.',
        'he' => ['windows', 'darwin', 'linux', 'android'],
        'diem' => [
            ['desktop', 'Điều khiển như ngồi trước máy', 'Chuột, bàn phím, gõ tiếng Việt, nhiều màn hình, nghe được tiếng máy kia. Hình tự chỉnh theo tốc độ mạng.'],
            ['mobile-screen-button', 'Dùng được từ điện thoại', 'Quét mã QR là vào máy tính. Cùng Wi-Fi thì không cần cài ứng dụng, mở bằng trình duyệt cũng được.'],
            ['hand-pointer', 'Điều khiển được điện thoại Android', 'Giúp người nhà, khách hàng chỉnh máy từ xa: bấm, vuốt, gõ tiếng Việt, nghe tiếng. Người cầm máy bật từng quyền và ngắt được bất cứ lúc nào.', '>=1.0.0-beta.3'],
            ['folder-open', 'Gửi và lấy tệp', 'Cả thư mục, tự gửi tiếp khi rớt mạng, đối chiếu SHA-256 sau khi nhận.'],
            ['shield-halved', 'Chủ máy luôn nắm quyền', 'Hỏi trước khi cho vào, chọn từng quyền, thanh báo luôn hiện trên màn hình, bấm Ngắt là dừng ngay.'],
            ['key', 'Vào máy của mình khi vắng người', 'Chỉ thiết bị đã tin cậy, thêm được mã hai bước. Mặc định tắt.'],
            ['clipboard-list', 'Có nhật ký', 'Ghi lại ai vào, lúc nào, làm gì. Sửa hay xóa nhật ký đều bị phát hiện.'],
        ],
        'luu_y' => ['Bản thử nghiệm, chưa ký số.', ['Máy Mac, Linux dùng Wayland và điện thoại điều khiển được máy khác nhưng chưa cho máy khác xem màn hình.', '<1.0.0-beta.3'], ['Máy Mac và Linux dùng Wayland điều khiển được máy khác nhưng chưa cho máy khác xem màn hình. iPhone dùng qua trình duyệt.', '>=1.0.0-beta.3'], ['Muốn cho máy khác điều khiển điện thoại Android, người cầm máy phải bật Chia sẻ màn hình và quyền Trợ năng trước.', '>=1.0.0-beta.3'], 'Kết nối qua Internet cần máy chủ kết nối của đơn vị. Cùng mạng thì không cần.', 'Không đọc mã kết nối cho người tự gọi đến xưng là ngân hàng, công an hay nhà mạng.'],
        'giay_phep' => 'Miễn phí trong thời gian thử nghiệm. Thư viện bên thứ ba liệt kê trong bộ cài.',
        'anh' => [['thachlink-1.webp', 'Điều khiển máy khác từ máy tính'], ['thachlink-2.webp', 'Điều khiển máy tính từ điện thoại']],
    ],
    'thachmedia' => [
        'ten' => 'ThachMedia Pro', 'cau' => 'Tải, chuyển đổi và sắp xếp video, nhạc, tệp',
        'mo_ta' => 'Dán liên kết là tải, tải tiếp được khi rớt mạng, đổi định dạng và cắt ghép ngay trong một cửa sổ.',
        'he' => ['windows', 'darwin', 'linux', 'android'],
        'diem' => [
            ['download', 'Tải nhiều luồng', 'Tạm dừng, tải tiếp, hẹn giờ, giới hạn tốc độ, đối chiếu SHA-256.'],
            ['film', 'Nhận diện video và nhạc', 'Chọn chất lượng, phụ đề, cả danh sách phát, từ các trang mà yt-dlp hỗ trợ.'],
            ['wand-magic-sparkles', 'Chuyển đổi và cắt ghép', 'Đổi định dạng, cắt đoạn, nén theo dung lượng, tách nhạc, ghép phụ đề.'],
            ['photo-film', 'Thư viện của bạn', 'Tìm, lọc, sửa thông tin bài hát, xem lại những gì đã tải.'],
            ['mobile-screen-button', 'Trên điện thoại Android', 'Bấm Chia sẻ ở ứng dụng khác rồi chọn ThachMedia. Chọn được chỉ tải qua Wi-Fi, tắt màn hình vẫn tải tiếp.', 'android'],
            ['puzzle-piece', 'Thành phần tải riêng', 'yt-dlp và FFmpeg chỉ cài khi bạn đồng ý, lấy từ trang chính thức và kiểm SHA-256.', '<1.0.0-beta.3'],
            ['puzzle-piece', 'Thành phần tải riêng', 'Trên máy tính, yt-dlp và FFmpeg chỉ cài khi bạn đồng ý, lấy từ trang chính thức và kiểm SHA-256. Trên điện thoại đã có sẵn trong ứng dụng.', '>=1.0.0-beta.3'],
            ['palette', '22 bộ màu', 'Mỗi bộ có bản sáng và bản tối, chỉnh cỡ chữ, tiếng Việt và tiếng Anh.'],
        ],
        'luu_y' => ['Phần mềm không vượt DRM, đăng nhập hay nội dung trả phí.', 'Chỉ tải nội dung bạn có quyền tải. Người dùng chịu trách nhiệm về bản quyền.', 'Một số trang thay đổi thường xuyên nên có lúc chưa tải được. Cập nhật yt-dlp ở trang Thành phần.'],
        'giay_phep' => 'Miễn phí trong thời gian thử nghiệm. Thư viện bên thứ ba liệt kê trong bộ cài.',
        'anh' => [['thachmedia-1.webp', 'Bốn giao diện trong 22 bộ màu'], ['thachmedia-2.webp', 'Tải, thư viện, chuyển đổi'], ['thachmedia-3.webp', 'Chạy trên Windows']],
    ],
    'androidthach' => [
        'ten' => 'Android Thạch', 'cau' => 'Chạy máy ảo Android trên máy tính',
        'mo_ta' => 'Tạo, nhân bản và sao lưu máy ảo Android, xoay ngang, mở toàn màn hình, kéo thả APK vào đúng máy. Có ứng dụng đi kèm cho điện thoại.',
        'he' => ['windows', 'darwin', 'linux', 'android'],
        'trang_rieng' => '/tai-android-thach.php', // dùng khi chưa nạp bản nào vào Trung tâm phần mềm
        'diem' => [
            ['layer-group', 'Nhiều máy ảo', 'Mỗi máy một dữ liệu riêng, nhân cấu hình và sao lưu khi máy đã dừng.'],
            ['mobile-screen', 'Kho mẫu thiết bị', 'Điện thoại, máy tính bảng và TV với kích thước màn hình tham chiếu.'],
            ['gauge-high', 'Tối ưu theo máy', 'Kiểm tra tăng tốc phần cứng và đề xuất cấu hình phù hợp.'],
            ['file-arrow-up', 'Cài APK', 'Nhận APK đơn và các gói APKM, APKS, XAPK tương thích.'],
        ],
        'luu_y' => ['Bản thử nghiệm. Lần đầu cần tải thành phần Android SDK từ Google sau khi đọc điều khoản.', 'Nên có từ 8 GB RAM, 25 GB trống và bật ảo hóa trong BIOS.', 'Các mẫu Xiaomi dùng Android Emulator, không kèm ROM HyperOS.', 'Bản Windows và macOS chưa có chữ ký nhà phát hành. APK dùng chữ ký thử nghiệm.'],
        'cai' => [
            'windows' => ['Windows 10, 11', ['Đang dùng bản cũ thì dừng máy ảo và chọn Thoát.', 'Mở tệp EXE, chọn Tiếp tục, rồi mở Android Thạch từ menu Start.']],
            'darwin' => ['macOS', ['Cài Python 3.10 trở lên kèm Tk từ python.org.', 'Giải nén, kéo Android Thạch vào Applications. Máy chip M dùng bản ARM64, máy chip Intel dùng bản 64-bit.']],
            'linux' => ['Linux', ['Ubuntu 22.04 trở lên: mở tệp DEB bằng trình cài ứng dụng.', 'Bản phân phối khác: cài Python 3.10 trở lên và Tk, giải nén, chạy <code>./run.sh</code> trong thư mục AndroidThach.']],
            'android' => ['Android 8 trở lên', ['Mở tệp APK đã tải và xác nhận cài.', 'Android hỏi quyền cài từ nguồn này: chỉ bật cho nguồn tin cậy, cài xong nên tắt lại.']],
        ],
        'giay_phep' => 'Mã nguồn mở theo GNU GPL v3, sửa đổi từ VietDroid © 2026 Vietdroid.com. Yêu cầu bộ mã tương ứng qua mục Issues của kho ViettelKhuVuc trên GitHub.',
        'anh' => [],
    ],
];
