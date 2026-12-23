-- Fresh, isolated in-memory database per request. No copied customer records.
CREATE TABLE customers (id INTEGER PRIMARY KEY, internal_links_access INTEGER, name TEXT);
INSERT INTO customers VALUES (1,1,'Học viên thử nghiệm 01'),(2,0,'Học viên thử nghiệm 02'),(3,1,'Học viên thử nghiệm 03');
CREATE TABLE internal_links (
  id INTEGER PRIMARY KEY, name TEXT, description TEXT, url TEXT, icon TEXT, color TEXT,
  open_new_tab INTEGER, status INTEGER, is_pinned INTEGER, sort_order INTEGER
);
INSERT INTO internal_links VALUES
 (1,'Cổng đào tạo','Khám phá khóa học','/khoa-hoc.php','fa-solid fa-book-open','#12a978',0,1,1,1),
 (2,'Thư viện tài liệu','Quy trình và hướng dẫn','/e-tai-lieu.php','fa-solid fa-folder-open','#315dc2',0,1,0,2),
 (3,'Dữ liệu kinh doanh','Bảng tổng hợp','/kho-du-lieu-excel.php','fa-solid fa-chart-column','#f79533',0,1,0,3),
 (4,'Tra cứu chứng chỉ','Xác nhận hoàn thành','/chung-chi-cua-toi.php','fa-solid fa-award','#8630b5',0,1,0,4),
 (5,'Liên kết thử nghiệm','Chỉ hiển thị liên kết','https://example.invalid/qa','fa-solid fa-link','#be0038',1,1,0,5),
 (6,'QA_LINK_DISABLED','','/sample.php','fa-solid fa-link','#000000',0,0,0,6);

CREATE TABLE document_categories (id INTEGER PRIMARY KEY, name TEXT);
INSERT INTO document_categories VALUES (1,'Kỹ năng tư vấn'),(2,'Nghiệp vụ bán hàng');
CREATE TABLE documents (
  id INTEGER PRIMARY KEY, title TEXT, description TEXT, category_id INTEGER, access_level TEXT,
  file_path TEXT, file_type TEXT, file_size INTEGER, status INTEGER, is_pinned INTEGER,
  created_at TEXT, updated_at TEXT, view_count INTEGER, download_count INTEGER
);
INSERT INTO documents VALUES
 (1,'Cẩm nang tư vấn dịch vụ','Hướng dẫn và bảng theo dõi thực hành.',1,'public',
 '/assets/documents/guide.pdf','pdf',21640,1,1,'2026-05-16','2026-05-20',18,4),
 (2,'Quy trình nội bộ','Nội dung chỉ dành cho lớp nghiệp vụ.',2,'elearning_only',
 '/assets/documents/private.xlsx','excel',18842,1,0,'2026-06-15','2026-07-10',10,3),
 (3,'Thực hành giao tiếp','Tình huống và gợi ý xử lý.',1,'public',
 '/assets/documents/guide.pdf','pdf',20000,1,0,'2026-03-20','2026-05-21',15,7),
 (4,'QA_DOCUMENT_DISABLED','',2,'public','/assets/documents/guide.pdf','pdf',123,0,0,'2026-05-20','2026-05-20',5,1);
CREATE TABLE document_files (
 id INTEGER PRIMARY KEY, document_id INTEGER, ten_hien_thi TEXT, file_path TEXT, file_size INTEGER,
 file_type TEXT, thu_tu INTEGER, download_count INTEGER DEFAULT 0
);
INSERT INTO document_files VALUES
 (11,1,'Tài liệu thực hành.pdf','/assets/documents/guide.pdf',21640,'pdf',1,3),
 (12,1,'Bảng đối chiếu.xlsx','/assets/documents/library.xlsx',15641,'excel',2,1),
 (21,2,'Nội bộ.xlsx','/assets/documents/private.xlsx',18842,'excel',1,3);
CREATE TABLE document_downloads (document_id INTEGER, customer_id INTEGER, document_file_id INTEGER, action TEXT, created_at TEXT);
INSERT INTO document_downloads VALUES (1,1,11,'download','2026-07-01'),(1,1,12,'view','2026-07-02'),(2,3,21,'download','2026-07-03');

CREATE TABLE excel_files (
 id INTEGER PRIMARY KEY, title TEXT, description TEXT, data_type TEXT, period_month INTEGER, period_year INTEGER,
 status INTEGER, is_pinned INTEGER, updated_at TEXT, created_at TEXT, download_count INTEGER DEFAULT 0
);
INSERT INTO excel_files VALUES
 (1,'Tổng hợp đăng ký mới','Theo dõi theo nhóm dịch vụ.','Phát triển mới',6,2026,1,1,'2026-07-02','2026-06-01',4),
 (2,'Báo cáo chăm sóc khách hàng','Tổng hợp thực hành nghiệp vụ.','Chăm sóc',5,2026,1,0,'2026-06-01','2026-05-01',0),
 (3,'QA_SALES_DISABLED','','',6,2026,0,0,'2026-07-02','2026-06-01',0);
CREATE TABLE excel_file_versions (
 id INTEGER PRIMARY KEY, excel_file_id INTEGER, version_number INTEGER, file_path TEXT, file_type TEXT,
 file_size INTEGER, note TEXT, created_at TEXT
);
INSERT INTO excel_file_versions VALUES
 (101,1,1,'/assets/documents/prior.xlsx','excel',17510,'QA_OLD_VERSION','2026-06-03'),
 (102,1,2,'/assets/documents/current.xlsx','excel',18420,'Cập nhật nhóm sản phẩm.','2026-07-02'),
 (103,2,1,'/assets/documents/guide.pdf','pdf',21824,'','2026-06-01'),
 (104,3,1,'/assets/documents/private.xlsx','excel',17000,'','2026-06-02');
CREATE TABLE excel_file_downloads (excel_file_id INTEGER, customer_id INTEGER, created_at TEXT);
INSERT INTO excel_file_downloads VALUES (1,1,'2026-06-15 13:15:00'),(2,3,'2026-06-20 14:00:00');

CREATE TABLE courses (
 id INTEGER PRIMARY KEY, title TEXT, description TEXT, thumbnail TEXT, status INTEGER, created_at TEXT,
 han_su_dung_thang INTEGER, certificate_template_id INTEGER, certificate_mode TEXT, pass_score_percent INTEGER
);
INSERT INTO courses VALUES
 (1,'Tư vấn giải pháp số','Luyện cách đặt câu hỏi và xác định nhu cầu.',NULL,1,'2026-07-01',12,NULL,'pass_exam',80),
 (2,'Chăm sóc khách hàng','Nắm vững cách tiếp nhận và xử lý phản hồi.',NULL,1,'2026-06-01',12,NULL,'pass_exam',80),
 (3,'Giới thiệu sản phẩm','Cách trình bày một gói dịch vụ.',NULL,1,'2026-05-01',0,NULL,'pass_exam',80),
 (4,'QA_COURSE_DISABLED','',NULL,0,'2026-04-01',0,NULL,'pass_exam',80);
CREATE TABLE course_chapters (id INTEGER PRIMARY KEY, course_id INTEGER, title TEXT, sort_order INTEGER);
INSERT INTO course_chapters VALUES (1,1,'Khởi đầu',1),(2,2,'Tiếp nhận phản hồi',1),(3,3,'Giới thiệu',1);
CREATE TABLE course_lessons (
 id INTEGER PRIMARY KEY, chapter_id INTEGER, title TEXT, lesson_type TEXT,
 content_url TEXT, file_path TEXT, quiz_id INTEGER, sort_order INTEGER
);
INSERT INTO course_lessons VALUES
 (11,1,'Kỹ năng lắng nghe','pdf',NULL,'/assets/documents/guide.pdf',NULL,1),
 (12,1,'Xác định nhu cầu','quiz',NULL,NULL,1,2),
 (21,2,'Lời chào','pdf',NULL,'/assets/documents/guide.pdf',NULL,1),
 (31,3,'Giới thiệu dịch vụ','pdf',NULL,'/assets/documents/guide.pdf',NULL,1);
CREATE TABLE course_lesson_progress (lesson_id INTEGER, customer_id INTEGER);
INSERT INTO course_lesson_progress VALUES (11,1),(21,1),(12,3);
CREATE TABLE certificates (
 id INTEGER PRIMARY KEY, course_id INTEGER, customer_id INTEGER, certificate_code TEXT, issued_at TEXT,
 image_path TEXT, final_score_percent INTEGER
);
INSERT INTO certificates VALUES
 (1,2,1,'TEST-002',datetime('now','-350 days'),NULL,95),
 (2,2,1,'TEST-001',datetime('now','-2 years'),NULL,88),
 (3,2,2,'QA_OTHER_ACCOUNT',datetime('now'),NULL,90);
CREATE TABLE quizzes (id INTEGER PRIMARY KEY, title TEXT, type TEXT, max_attempts INTEGER, status INTEGER, created_at TEXT);
INSERT INTO quizzes VALUES
 (1,'Tư vấn dịch vụ','trac_nghiem',3,1,'2026-06-01'),
 (2,'Đánh giá buổi học','khao_sat',NULL,1,'2026-05-01'),
 (3,'QA_QUIZ_DISABLED','trac_nghiem',3,0,'2026-04-01');
CREATE TABLE quiz_responses (
 id INTEGER PRIMARY KEY, quiz_id INTEGER, customer_id INTEGER, attempt_number INTEGER, score INTEGER,
 total_questions INTEGER, is_passed INTEGER, time_taken_seconds INTEGER, created_at TEXT
);
INSERT INTO quiz_responses VALUES
 (101,1,1,1,6,10,0,91,'2026-07-01 09:20:34'),
 (102,1,1,2,4,5,1,61,'2026-07-02 10:21:35'),
 (103,1,2,1,10,10,1,100,'2026-07-03 10:22:00'),
 (104,3,1,1,4,5,1,99,'2026-02-02 10:20:00');
ALTER TABLE quizzes ADD COLUMN description TEXT DEFAULT 'Kiến thức và kỹ năng thực hành';
ALTER TABLE quizzes ADD COLUMN time_limit_minutes INTEGER DEFAULT 15;
ALTER TABLE quizzes ADD COLUMN so_cau_random INTEGER DEFAULT 0;
ALTER TABLE quizzes ADD COLUMN pass_score_percent INTEGER DEFAULT 80;
CREATE TABLE quiz_questions (id INTEGER PRIMARY KEY, quiz_id INTEGER);
INSERT INTO quiz_questions VALUES (1,1),(2,1),(3,2);
