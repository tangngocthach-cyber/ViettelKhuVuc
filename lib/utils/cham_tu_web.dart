/// Bổ sung thao tác cho hai trang chấm tủ cùng miền trong WebView.
/// Các điều khiển bản đồ, đăng nhập, kiểm tra quyền và lưu vẫn do web xử lý.
class ChamTuWeb {
  static const enhance = r'''
    (() => {
      const el = id => document.getElementById(id);
      const markerPair = value => {
        const match = /^(-?\d{1,3}\.\d{1,9}),\s*(-?\d{1,3}\.\d{1,9})$/.exec(value || '');
        if (!match || Math.abs(Number(match[1])) > 90 || Math.abs(Number(match[2])) > 180) return '';
        return match[1] + ',' + match[2];
      };
      if (location.pathname === '/ban-do-cham-tu.php') {
        const create = el('ct-tao-moi');
        const selection = el('vk-selection');
        if (!create || !selection) return;
        // Truyền ghim vừa chọn trong fragment nội bộ, không gửi tọa độ qua URL máy chủ.
        create.addEventListener('click', ev => {
          if (ev.defaultPrevented || !ev.isTrusted) return;
          const to = new URL(create.href, location.href);
          if (to.origin !== location.origin || to.pathname !== '/chon-vi-tri-cham-tu.php') return;
          const pin = selection.hidden ? '' :
            markerPair(selection.querySelector('#vk-position .vk-copy')?.dataset.coord);
          to.hash = pin ? 'ghim=' + pin : '';
          create.href = to.href;
        });
        return;
      }
      if (location.pathname !== '/chon-vi-tri-cham-tu.php') return;
      const form = el('bang-form'), deck = el('nhom-nut-noi'), input = el('o-toa-do-nhap');
      const go = el('nut-di-toi-toa-do'), panel = el('hop-nhap-toa-do');
      if (!form || !deck || !input || !go || !panel || !el('nut-luu') || !el('ban-do')) return;
      if (location.hash.startsWith('#ghim=')) {
        const pin = markerPair(location.hash.slice(6));
        history.replaceState(history.state, '', location.pathname + location.search);
        if (pin) {
          panel.style.display = 'block';
          input.value = pin;
          // Dùng trình kiểm tra tọa độ sẵn có. Người dùng vẫn phải chọn loại tủ và tự lưu.
          go.click();
        }
      }
      // Trang mới có giao diện riêng sẽ giữ nguyên mọi điều khiển của nó.
      if (document.body.hasAttribute('data-vk-map') || !el('nut-huy') ||
          !el('toa-do-hien-tai') || el('vkv-cabinet-mobile')) return;
      const controls = [
        ['nut-giao-thong', 'Giao thông', 'M3 19l3-13h12l3 13M12 5v4m0 4v2m0 3v3'],
        ['nut-do-khoang-cach', 'Đo cự ly', 'M3 15L15 3l6 6L9 21zM12 6l3 3m-6 0l2 2m-5 1l3 3'],
        ['nut-mo-toa-do', 'Đi tới', 'M3 10l18-7-7 18-3-8z'],
        ['nut-vi-tri-toi', 'Vị trí', 'M12 2v3m0 14v3M2 12h3m14 0h3M19 12a7 7 0 1 0-14 0 7 7 0 1 0 14 0M14 12a2 2 0 1 0-4 0 2 2 0 1 0 4 0']
      ];
      if (controls.some(([id]) => !deck.contains(el(id)))) return;
      const css = document.createElement('style');
      css.id = 'vkv-cabinet-mobile';
      // Thanh công cụ thành cột nút nhỏ nổi bên phải, thu gọn được; bản đồ chiếm
      // gần trọn màn hình; phiếu thông tin kéo xuống được và nằm bên cạnh khi xoay ngang.
      css.textContent = `
        #nhom-nut-noi{position:fixed;inset:auto 8px auto auto;top:64px;display:flex;flex-direction:column;
          align-items:center;gap:6px;background:none;padding:0;margin:0;width:auto;max-width:none;box-shadow:none;z-index:1005}
        #nhom-nut-noi .nut-tron,#nhom-nut-noi .vkv-nut{display:flex;flex-direction:column;align-items:center;
          justify-content:center;gap:1px;width:46px;height:46px;border:0;border-radius:14px;padding:0;
          background:rgba(255,255,255,.96);color:#173650;font:700 9px/1.1 system-ui;box-shadow:0 2px 10px #14314a38}
        #nhom-nut-noi .dang-bat,#nhom-nut-noi .nut-tron:active,#nhom-nut-noi .vkv-bat{color:#fff;background:#cc0033}
        #nhom-nut-noi #nut-vi-tri-toi:not(:active){color:#be0030}
        #nhom-nut-noi.vkv-gon .nut-tron:not(#nut-vi-tri-toi),
        #nhom-nut-noi.vkv-gon .vkv-nut:not(#vkv-thu){display:none}
        #huong-dan{font:600 12px/1.35 system-ui;color:#18324b;max-width:76vw;padding:6px 10px;border-radius:12px}
        #hop-nhap-toa-do{max-height:44vh;overflow:auto}
        #bang-form{z-index:1012;box-sizing:border-box;max-height:54vh;max-height:54dvh;overflow:auto;
          padding:0 14px calc(12px + env(safe-area-inset-bottom));color:#132f47;
          border-radius:18px 18px 0 0;box-shadow:0 -5px 20px #14314a30;transition:transform .22s ease}
        #bang-form #vkv-keo{position:sticky;top:0;z-index:2;display:block;width:100%;height:40px;margin:0 0 4px;
          border:0;background:inherit;background-color:#fff;color:#35566f;font:700 12px system-ui}
        #bang-form.vkv-gon{transform:translateY(calc(100% - 44px));overflow:hidden}
        #bang-form #toa-do-hien-tai{font:600 13px/1.5 system-ui;user-select:text;color:#265775}
        #bang-form :is(input,textarea){font-size:16px}
        #bang-form #nut-luu{position:sticky;bottom:0}
        #bang-form #nut-huy{min-height:36px}
        @media(orientation:landscape) and (max-height:540px){
          #bang-form{left:auto;right:0;top:0;bottom:0;width:min(360px,48vw);max-height:none;border-radius:18px 0 0 18px}
          #nhom-nut-noi{right:auto;left:8px;top:56px;flex-wrap:wrap;max-height:calc(100vh - 64px)}
          #nhom-nut-noi .nut-tron,#nhom-nut-noi .vkv-nut{width:40px;height:40px}}
        @media(prefers-reduced-motion:reduce){#bang-form{transition:none}}
      `;
      document.head.append(css);
      const hinh = path => {
        const svg = document.createElementNS('http://www.w3.org/2000/svg','svg');
        for (const [key,value] of Object.entries({viewBox:'0 0 24 24',width:'20',height:'20',
             stroke:'currentColor','stroke-width':'1.9','stroke-linecap':'round',
             'stroke-linejoin':'round',fill:'none','aria-hidden':'true'})) svg.setAttribute(key,value);
        const shape = document.createElementNS(svg.namespaceURI,'path');
        shape.setAttribute('d',path);
        svg.append(shape);
        return svg;
      };
      for (const [id, label, path] of controls) {
        const btn = el(id);
        btn.setAttribute('aria-label', label);
        btn.replaceChildren(hinh(path), document.createTextNode(label));
      }
      const nutMoi = (id, ten, path) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.id = id;
        b.className = 'vkv-nut';
        b.setAttribute('aria-label', ten);
        b.replaceChildren(hinh(path), document.createTextNode(ten));
        return b;
      };
      const nho = (k, v) => {
        try {
          if (v === undefined) return localStorage.getItem(k);
          localStorage.setItem(k, v);
        } catch (_) {}
        return null;
      };
      const thu = nutMoi('vkv-thu', 'Thu gọn', 'M5 7h14M5 12h14M5 17h14');
      const apThu = gon => {
        deck.classList.toggle('vkv-gon', gon);
        thu.setAttribute('aria-expanded', String(!gon));
        thu.lastChild.textContent = gon ? 'Công cụ' : 'Thu gọn';
      };
      thu.addEventListener('click', ev => {
        ev.stopPropagation();
        const gon = !deck.classList.contains('vkv-gon');
        nho('vkvCongCuGon', gon ? '1' : '0');
        apThu(gon);
      });
      deck.prepend(thu);
      apThu(nho('vkvCongCuGon') === '1');

      // Lớp ảnh vệ tinh, bật tắt trên bản đồ đang mở.
      const veTinh = nutMoi('vkv-ve-tinh', 'Vệ tinh', 'M12 3l9 5-9 5-9-5zM3 13l9 5 9-5');
      let lop = null;
      veTinh.addEventListener('click', ev => {
        ev.stopPropagation();
        const map = window.__vkvBanDo;
        if (!map || !window.L) return;
        if (lop) {
          map.removeLayer(lop);
          lop = null;
        } else {
          lop = window.L.tileLayer(
            'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
            {attribution: 'Tiles &copy; Esri', maxZoom: 19, maxNativeZoom: 18}).addTo(map);
        }
        veTinh.classList.toggle('vkv-bat', !!lop);
        veTinh.setAttribute('aria-pressed', String(!!lop));
      });
      deck.append(veTinh);

      // Nút kéo phiếu thông tin xuống để nhìn bản đồ, chạm lại để mở.
      const keo = document.createElement('button');
      keo.type = 'button';
      keo.id = 'vkv-keo';
      const apKeo = gon => {
        form.classList.toggle('vkv-gon', gon);
        keo.setAttribute('aria-expanded', String(!gon));
        keo.textContent = gon ? '▲ Mở phiếu thông tin' : '▼ Thu phiếu, xem bản đồ';
        if (gon) form.scrollTop = 0;
      };
      keo.addEventListener('click', ev => {
        ev.stopPropagation();
        apKeo(!form.classList.contains('vkv-gon'));
      });
      form.prepend(keo);
      apKeo(false);
      // Phiếu đóng lại thì lần mở sau hiện đầy đủ.
      new MutationObserver(() => {
        if (getComputedStyle(form).display === 'none' && form.classList.contains('vkv-gon')) apKeo(false);
      }).observe(form, {attributes: true, attributeFilter: ['style', 'class', 'hidden']});
    })();
  ''';
}
