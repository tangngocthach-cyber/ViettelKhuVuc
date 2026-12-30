/* Trang tài khoản và đăng nhập: thanh truy cập nhanh, hiện/ẩn mật khẩu.
 * Chỉ sắp xếp lại phần đã có; không thêm chức năng giả, không đọc giá trị ô nhập. */
(() => {
  const trang = document.body.getAttribute('data-vh-page') || '';
  const tao = (the, lop, chu) => {
    const e = document.createElement(the);
    if (lop) e.className = lop;
    if (chu) e.textContent = chu;
    return e;
  };
  const bieuTuong = (ten) => {
    const i = tao('i', 'fa-solid ' + ten);
    i.setAttribute('aria-hidden', 'true');
    return i;
  };
  const nutMatKhau = (o) => {
    if (o.dataset.vkvMat) return;
    o.dataset.vkvMat = '1';
    const boc = tao('div', 'vkv-mk');
    o.parentNode.insertBefore(boc, o);
    boc.appendChild(o);
    const nut = tao('button', 'vkv-mk-nut');
    nut.type = 'button';
    nut.setAttribute('aria-label', 'Hiện mật khẩu');
    nut.appendChild(bieuTuong('fa-eye'));
    nut.addEventListener('click', () => {
      const hien = o.type === 'password';
      o.type = hien ? 'text' : 'password';
      nut.firstChild.className = 'fa-solid ' + (hien ? 'fa-eye-slash' : 'fa-eye');
      nut.setAttribute('aria-label', hien ? 'Ẩn mật khẩu' : 'Hiện mật khẩu');
    });
    boc.appendChild(nut);
  };
  document.querySelectorAll('input[type=password]').forEach(nutMatKhau);

  if (trang === 'tai-khoan-dang-nhap') {
    const khung = document.querySelector('body > .container.py-5');
    if (!khung || khung.querySelector('.vkv-dn-gioi-thieu')) return;
    const email = khung.querySelector('input[type=email]');
    if (email) email.autocomplete = 'username';
    khung.querySelectorAll('input[data-vkv-mat]').forEach((o) => (o.autocomplete = 'current-password'));
    const a = tao('aside', 'vkv-dn-gioi-thieu');
    a.append(tao('p', 'vkv-dn-nhan', 'Viettel Khu Vực'), tao('p', 'vkv-dn-tieu-de', 'Một tài khoản cho Website, Ứng dụng và Chat'));
    const ds = tao('ul');
    [['fa-receipt', 'Theo dõi đơn hàng và hóa đơn'], ['fa-comments', 'Nhắn tin với nhân viên hỗ trợ'], ['fa-shield-halved', 'Đổi mật khẩu, quản lý hồ sơ']].forEach(([bt, chu]) => {
      const li = tao('li');
      li.append(bieuTuong(bt), tao('span', '', chu));
      ds.appendChild(li);
    });
    a.appendChild(ds);
    khung.insertBefore(a, khung.firstChild);
    khung.classList.add('vkv-dn');
    return;
  }

  const khung = document.querySelector('.tk-page');
  if (!khung || khung.querySelector('.vkv-tk-nav')) return;
  const oTen = khung.querySelector('#tkName');
  const oMk = khung.querySelector('input[data-vkv-mat]');
  const hoSo = oTen && oTen.closest('.card');
  const baoMat = oMk && oMk.closest('.card');
  const donHang = khung.querySelector('#don-hang');
  const yeuThich = donHang && donHang.previousElementSibling;
  const nav = tao('nav', 'vkv-tk-nav');
  nav.setAttribute('aria-label', 'Truy cập nhanh tài khoản');
  const them = (chu, bt, dich, lop) => {
    const a = tao('a', lop);
    if (typeof dich === 'string') a.href = dich;
    else {
      if (!dich) return;
      if (!dich.id) dich.id = 'vkv-muc-' + nav.childElementCount;
      a.href = '#' + dich.id;
      dich.classList.add('vkv-neo');
    }
    a.append(bieuTuong(bt), tao('span', '', chu));
    nav.appendChild(a);
  };
  them('Hồ sơ', 'fa-user', hoSo);
  them('Bảo mật', 'fa-shield-halved', baoMat);
  them('Đơn hàng', 'fa-box', donHang);
  if (yeuThich && yeuThich.matches('section')) them('Yêu thích', 'fa-heart', yeuThich);
  them('Tin nhắn', 'fa-comments', '/chat.php');
  them('Giỏ hàng', 'fa-cart-shopping', '/gio-hang.php');
  const thoat = khung.querySelector('a[href*="dang-xuat"]');
  if (thoat) them('Đăng xuất', 'fa-right-from-bracket', thoat.getAttribute('href'), 'vkv-thoat');
  const dau = khung.querySelector(':scope > h1');
  khung.insertBefore(nav, dau ? dau.nextSibling : khung.firstChild);
  khung.classList.add('vkv-tk');
})();
