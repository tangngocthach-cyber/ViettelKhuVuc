"""Máy đọc VieNeu chạy trên máy người dùng cho Thạch Voice AI Studio.

Chỉ nghe ở 127.0.0.1 nên máy khác không gọi được. Văn bản không rời khỏi máy.
  GET  /giong              -> {"giong": [tên giọng]}
  POST /doc {text, giong}  -> PCM 16 bit đơn kênh, tần số mẫu ở header X-Sample-Rate
"""
import json
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np

CONG = 8777
NGUON_CHO_PHEP = {"https://viettelkhuvuc.com", "https://www.viettelkhuvuc.com", "http://localhost:8000", "http://127.0.0.1:8000"}
TOI_DA = 2000  # ký tự mỗi lần đọc; trang web đã tự chia đoạn


def nap_may():
    from vieneu import Vieneu
    return Vieneu()


def ds_giong(may):
    ds = []
    for muc in may.list_preset_voices():
        # thư viện trả về (mô tả, mã) hoặc chỉ tên
        ds.append(muc[-1] if isinstance(muc, (tuple, list)) else muc)
    return ds


def tao_xu_ly(may):
    khoa = threading.Lock()
    ten_hop_le = ds_giong(may)

    class XuLy(BaseHTTPRequestHandler):
        def _tra(self, ma, than=b"", loai="text/plain; charset=utf-8", them=None):
            self.send_response(ma)
            nguon = self.headers.get("Origin")
            if nguon in NGUON_CHO_PHEP:
                self.send_header("Access-Control-Allow-Origin", nguon)
                self.send_header("Access-Control-Allow-Headers", "Content-Type")
                self.send_header("Access-Control-Allow-Private-Network", "true")
                self.send_header("Access-Control-Expose-Headers", "X-Sample-Rate")
                self.send_header("Vary", "Origin")
            self.send_header("Content-Type", loai)
            self.send_header("Content-Length", str(len(than)))
            for k, v in (them or {}).items():
                self.send_header(k, v)
            self.end_headers()
            self.wfile.write(than)

        def _nguon_la(self):
            nguon = self.headers.get("Origin")
            return nguon is not None and nguon not in NGUON_CHO_PHEP

        def do_OPTIONS(self):
            self._tra(403 if self._nguon_la() else 204)

        def do_GET(self):
            if self._nguon_la():
                return self._tra(403)
            if self.path != "/giong":
                return self._tra(404)
            self._tra(200, json.dumps({"giong": ten_hop_le}, ensure_ascii=False).encode(), "application/json")

        def do_POST(self):
            if self._nguon_la():
                return self._tra(403)
            if self.path != "/doc":
                return self._tra(404)
            try:
                dai = int(self.headers.get("Content-Length", "0"))
                if not 0 < dai <= 20000:
                    return self._tra(413, "Nội dung quá dài".encode())
                yc = json.loads(self.rfile.read(dai))
                text = str(yc.get("text", "")).strip()[:TOI_DA]
                giong = yc.get("giong")
                if not text or giong not in ten_hop_le:
                    return self._tra(400, "Thiếu nội dung hoặc không có giọng này".encode())
                with khoa:  # mô hình đọc lần lượt
                    am = may.infer(text, voice=giong)
                pcm = (np.clip(np.asarray(am, dtype=np.float32).reshape(-1), -1, 1) * 32767).astype("<i2")
                rate = getattr(may, "sample_rate", 48000)
                self._tra(200, pcm.tobytes(), "application/octet-stream", {"X-Sample-Rate": str(rate)})
            except Exception as loi:  # trả lỗi cho trang web hiển thị
                self._tra(500, str(loi).encode()[:500])

        def log_message(self, *a):
            pass  # không ghi nội dung ra màn hình

    return XuLy


def main():
    print("Đang nạp mô hình (lần đầu sẽ tải về, chờ vài phút)...")
    may = nap_may()
    chu = ThreadingHTTPServer(("127.0.0.1", CONG), tao_xu_ly(may))
    print(f"Máy đọc đã sẵn sàng tại http://127.0.0.1:{CONG} — giữ cửa sổ này mở.")
    try:
        chu.serve_forever()
    except KeyboardInterrupt:
        sys.exit(0)


if __name__ == "__main__":
    main()
