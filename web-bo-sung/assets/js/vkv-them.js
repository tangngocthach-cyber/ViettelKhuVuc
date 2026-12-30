/* Viettel Khu Vực: nạp phần giao diện bổ sung theo trang.
 * Bật bằng MỘT dòng trong includes/header.php, trước </head>:
 *   <script defer src="/assets/js/vkv-them.js?v=1"></script>
 * Tắt: xóa dòng đó. Không đụng dữ liệu, không gửi gì lên máy chủ. */
(() => {
  const trang = (document.body && document.body.getAttribute('data-vh-page')) || '';
  const nap = (the, thuocTinh) => {
    const e = document.createElement(the);
    Object.assign(e, thuocTinh);
    document.head.appendChild(e);
    return e;
  };
  if (trang === 'tai-khoan' || trang === 'tai-khoan-dang-nhap') {
    nap('link', { rel: 'stylesheet', href: '/assets/css/vkv-tai-khoan.css?v=1' });
    nap('script', { src: '/assets/js/vkv-tai-khoan.js?v=1' });
  }
  // Trang có bản đồ Leaflet: bật lớp chủ quyền Hoàng Sa - Trường Sa.
  if (window.L && window.L.Map) nap('script', { src: '/assets/js/vkv-chu-quyen.js?v=1' });
})();
