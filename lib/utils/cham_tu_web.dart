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
        ['nut-vi-tri-toi', 'Vị trí tôi', 'M12 2v3m0 14v3M2 12h3m14 0h3M19 12a7 7 0 1 0-14 0 7 7 0 1 0 14 0M14 12a2 2 0 1 0-4 0 2 2 0 1 0 4 0']
      ];
      if (controls.some(([id]) => !deck.contains(el(id)))) return;
      const css = document.createElement('style');
      css.id = 'vkv-cabinet-mobile';
      css.textContent = `
        #nhom-nut-noi{position:fixed;inset:auto 10px calc(14px + env(safe-area-inset-bottom)) 10px;
          display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:2px;background:#fff;
          max-width:450px;margin:auto;padding:5px;border-radius:17px;box-shadow:0 3px 18px #172c4430}
        #nhom-nut-noi .nut-tron{flex-direction:column;gap:3px;border-radius:12px;width:auto;
          height:54px;padding:2px;font:600 11px/1.2 system-ui;color:#173650;box-shadow:none}
        #nhom-nut-noi .dang-bat,#nhom-nut-noi .nut-tron:active{color:white;background:#cc0033}
        #nhom-nut-noi #nut-vi-tri-toi:not(:active){color:#be0030;background:#fff0f2}
        #huong-dan{font-weight:600;color:#18324b}
        #hop-nhap-toa-do{max-height:48vh;overflow:auto}
        #bang-form{z-index:1012;box-sizing:border-box;max-height:58vh;max-height:58dvh;
          padding:14px 14px calc(14px + env(safe-area-inset-bottom));color:#132f47;
          border-radius:18px 18px 0 0;box-shadow:0 -5px 20px #14314a30}
        #bang-form #toa-do-hien-tai{font:600 13px/1.5 system-ui;user-select:text;color:#265775}
        #bang-form :is(input,textarea){font-size:16px}
        #bang-form #nut-luu{position:sticky;bottom:0}
        #bang-form #nut-huy{min-height:36px}
        @media(max-height:400px){#bang-form{max-height:76vh}#bang-form #nut-luu{position:static}
          #nhom-nut-noi .nut-tron{height:46px;font-size:10px}#huong-dan{font-size:12px;padding:6px}}
      `;
      document.head.append(css);
      for (const [id, label, path] of controls) {
        const btn = el(id);
        const svg = document.createElementNS('http://www.w3.org/2000/svg','svg');
        for (const [key,value] of Object.entries({viewBox:'0 0 24 24',width:'21',height:'21',
             stroke:'currentColor','stroke-width':'1.9','stroke-linecap':'round',
             'stroke-linejoin':'round',fill:'none','aria-hidden':'true'})) svg.setAttribute(key,value);
        const shape = document.createElementNS(svg.namespaceURI,'path');
        shape.setAttribute('d',path);
        svg.append(shape);
        btn.replaceChildren(svg,document.createTextNode(label));
      }
    })();
  ''';
}
