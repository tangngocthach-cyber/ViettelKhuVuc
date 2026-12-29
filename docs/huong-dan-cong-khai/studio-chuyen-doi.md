# Studio · Chuyển đổi định dạng

Studio 1.0.1 · 29/12/2026

Từ tài liệu, ảnh đến video và âm thanh

Đã có ảnh kiểm tra hosting 29/12; các dịch vụ AI/CloudConvert thật chưa nghiệm thu.

## Bài 1. Mở Studio và chọn định dạng

Chuẩn bị nguồn, tìm phép chuyển đổi phù hợp.

1. Vào Công cụ → Chuyển đổi định dạng hoặc mở /cong-cu-chuyen-doi-pro.php.
2. Chọn tệp mẫu, tìm tên định dạng hoặc nhóm tài liệu, ảnh, video/âm thanh, tệp nén.
3. Kiểm tra loại nguồn và đầu ra có tương thích. Định dạng cần dịch vụ mạng có thể yêu cầu cấu hình.
4. Chọn đích, kiểm tra thông số và chuyển đổi.
5. Tải bản kết quả, mở thử và giữ nguyên tệp nguồn.

**Lưu ý:** Không tải lên tài liệu mật, dữ liệu khách hàng hoặc nội dung không được phép xử lý ngoài máy.

**Thực hành:** Chuyển một ảnh PNG mẫu sang JPEG và mở thử.

## Bài 2. PDF và Office

Chuyển tài liệu và kiểm tra bố cục.

1. Chọn PDF hoặc DOCX/XLSX/PPTX mẫu, tìm định dạng đích.
2. Nếu là PDF ảnh quét, chọn chế độ nhận dạng phù hợp khi có. AI cần cấu hình/hạn mức hiện hành.
3. Chọn xuất, mở tệp bằng trình đọc tương thích, so sánh số trang, chữ tiếng Việt và bảng.
4. Với XLSX, kiểm tra từng sheet và số liệu; với PPTX kiểm tra thứ tự slide.
5. Nếu cần tài liệu trình ký, so sánh từng trang trước khi gửi.

**Lưu ý:** Bảng tính sang PDF/Word chưa giữ màu ô và biểu đồ đầy đủ; PPTX chưa dựng biểu đồ. AI có thể đọc sai.

**Thực hành:** Dùng tài liệu mẫu 2 trang và đối chiếu ít nhất 3 điểm nội dung.

## Bài 3. Ảnh, tệp kỹ thuật và nén

Hiểu định dạng được hỗ trợ, không làm hỏng bản gốc.

1. Chọn định dạng ảnh đầu vào hoặc đầu ra cần dùng, kể cả HEIC/RAW/PSD khi bộ giải mã hỗ trợ.
2. Với DXF hoặc AI, kiểm tra bản xem trước và kích thước.
3. Với DWG/CDR/EPS/DOC/PPT cũ, kiểm tra trạng thái CloudConvert và quyền gửi tệp.
4. Với tệp nén, chọn đầu ra/thao tác có sẵn, kiểm tra nội dung trước khi giải nén.
5. So sánh kết quả bằng phần mềm đích.

**Lưu ý:** DXF chưa vẽ HATCH; 7z mã hóa chưa mở được; RAW thực tế chưa nghiệm thu.

**Thực hành:** Đổi một ảnh mẫu và thử một tệp nén không mật khẩu.

## Bài 4. Video, âm thanh và chép lời

Từ nội dung tự có đến định dạng sử dụng được.

1. Chọn tệp video/âm thanh do mình sở hữu. Kiểm tra bộ xử lý FFmpeg trên máy có tải được.
2. Chọn định dạng xuất, chất lượng và các thông số phù hợp.
3. Nếu dùng chép lời SRT/Word, chọn chức năng và kiểm tra điều kiện AI.
4. Sau khi xuất, phát thử toàn bộ hoặc các đoạn đầu, giữa, cuối; so khớp tiếng và hình.
5. Rà từng câu phụ đề, đặc biệt tên riêng và số liệu.

**Lưu ý:** Không gửi dữ liệu mật lên dịch vụ ngoài. Không dùng để tái tạo hoặc phân phối nội dung không được phép.

**Thực hành:** Chuyển video tự quay ngắn và kiểm tra thời lượng/kích thước.

## Bài 5. Lỗi và hiệu năng

Tìm nguyên nhân trước khi đổi công cụ.

1. Nếu tải thư viện chậm, kiểm tra mạng và bộ xử lý đã tải xong; hệ thống có CDN dự phòng và kiểm SHA-256.
2. Thử tệp mẫu nhỏ để phân biệt lỗi định dạng và lỗi tài nguyên.
3. Nếu báo hết hạn mức AI/CloudConvert, chờ theo quy định hoặc chọn phép xử lý cục bộ.
4. Mở lại URL cũ với ?ban=cu nếu còn được hệ thống hỗ trợ và cần tạm quay lại.
5. Báo phiên bản, loại tệp mẫu, kích thước, trình duyệt và lỗi đã che dữ liệu.

**Lưu ý:** Safari, Gemini và CloudConvert thật chưa được xác minh trong đợt trước.

**Thực hành:** Thử chuyển một tệp nhỏ và ghi kết quả, không dùng tài liệu thật.
