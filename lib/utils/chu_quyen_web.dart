/// Lớp chủ quyền cho mọi bản đồ Leaflet của trang nhà: khi thu nhỏ bản đồ,
/// hiện rõ hai quần đảo Hoàng Sa và Trường Sa thuộc Việt Nam.
/// Mã này giống hệt assets/js/vkv-chu-quyen.js trên Website.
class ChuQuyenWeb {
  static const script = r'''
(() => {
  if (window.__vkvChuQuyen) return;
  const co = '<svg viewBox="0 0 30 20" width="18" height="12" aria-hidden="true" style="vertical-align:-1px"><path fill="#da251d" d="M0 0h30v20H0z"/><path fill="#ff0" d="M15 4l1.35 4.15h4.36l-3.53 2.56 1.35 4.14-3.53-2.56-3.53 2.56 1.35-4.14-3.53-2.56h4.36z"/></svg>';
  const dao = [
    [16.45, 112.0, 'HOÀNG SA', 'Đặc khu Hoàng Sa, TP. Đà Nẵng'],
    [9.9, 114.0, 'TRƯỜNG SA', 'Đặc khu Trường Sa, tỉnh Khánh Hòa']
  ];
  const chay = () => {
    const L = window.L;
    if (!L || !L.Map || !L.Evented || !L.divIcon) return false;
    if (window.__vkvChuQuyen) return true;
    window.__vkvChuQuyen = true;
    const roi = new WeakSet();
    const ve = map => {
      if (!map.getPane('vkvChuQuyen')) {
        const pane = map.createPane('vkvChuQuyen');
        pane.style.zIndex = 590;
        pane.style.pointerEvents = 'none';
      }
      const lop = L.layerGroup();
      let bat = true, nut = null;
      const lai = () => {
        const z = map.getZoom();
        lop.clearLayers();
        if (nut) nut.style.display = z <= 11 ? '' : 'none';
        if (!bat || z > 11) return;
        const co11 = z <= 3 ? 9 : z <= 5 ? 11 : 12;
        for (const [lat, lng, ten, thuoc] of dao) {
          const html = '<div style="transform:translate(-50%,-50%);display:inline-block;white-space:nowrap;text-align:center;' +
            'background:rgba(255,255,255,.93);border:1.5px solid #da251d;border-radius:9px;padding:2px 7px;' +
            'box-shadow:0 2px 8px rgba(0,0,0,.25);color:#a3120b;font:800 ' + co11 + 'px/1.35 system-ui,Roboto,sans-serif">' +
            co + ' QUẦN ĐẢO ' + ten + ' – VIỆT NAM' +
            (z >= 7 ? '<div style="font-weight:600;font-size:10px;color:#27455f">' + thuoc + '</div>' : '') + '</div>';
          L.marker([lat, lng], {
            pane: 'vkvChuQuyen', interactive: false, keyboard: false,
            icon: L.divIcon({className: 'vkv-chu-quyen', html, iconSize: [0, 0]})
          }).addTo(lop);
        }
      };
      const DieuKhien = L.Control.extend({
        options: {position: 'bottomleft'},
        onAdd() {
          nut = L.DomUtil.create('button', 'vkv-chu-quyen-nut');
          nut.type = 'button';
          nut.title = 'Bật hoặc tắt lớp chủ quyền biển đảo';
          nut.setAttribute('aria-pressed', 'true');
          nut.innerHTML = co + ' Chủ quyền';
          nut.style.cssText = 'border:1px solid #c9d3dd;border-radius:8px;background:#fff;color:#17324a;padding:5px 8px;font:700 11px system-ui';
          L.DomEvent.disableClickPropagation(nut);
          L.DomEvent.on(nut, 'click', () => {
            bat = !bat;
            nut.setAttribute('aria-pressed', String(bat));
            nut.style.opacity = bat ? '1' : '.55';
            lai();
          });
          return nut;
        }
      });
      map.addControl(new DieuKhien());
      lop.addTo(map);
      map.on('zoomend', lai);
      lai();
    };
    const thay = map => {
      if (roi.has(map) || !map._loaded) return;
      roi.add(map);
      setTimeout(() => { window.__vkvBanDo = map; ve(map); dispatchEvent(new CustomEvent('vkv:bando', {detail: map})); }, 0);
    };
    const fire = L.Map.prototype.fire;
    L.Map.prototype.fire = function (...a) {
      const kq = fire.apply(this, a);
      thay(this);
      return kq;
    };
    L.Map.addInitHook(function () { this.whenReady(() => thay(this)); });
    // Bản đồ tạo trước khi đoạn mã này chạy: đổi bề rộng vài điểm ảnh để nó tự phát sự kiện.
    document.querySelectorAll('.leaflet-container').forEach(el => {
      const rong = el.style.width;
      el.style.width = (el.clientWidth - 4) + 'px';
      dispatchEvent(new Event('resize'));
      setTimeout(() => { el.style.width = rong; dispatchEvent(new Event('resize')); }, 160);
    });
    return true;
  };
  if (!chay()) {
    let lan = 0;
    const hen = setInterval(() => { if (chay() || ++lan > 40) clearInterval(hen); }, 250);
  }
})();
''';
}
