"""Cho máy nhận dạng nghe lại tệp đã tạo để kiểm phát âm tiếng Việt."""
import sys
from faster_whisper import WhisperModel

m = WhisperModel("small", device="cpu", compute_type="int8")
text = " ".join(s.text for s in m.transcribe(sys.argv[1], language="vi")[0]).lower()
print("Nghe lai:", text)
can = ["xin chào", "quý khách", "khu vực", "kế hoạch", "cửa hàng", "bà con"]
dung = [t for t in can if t in text]
print(f"Khop {len(dung)}/{len(can)}:", dung)
assert len(dung) >= 3, "phát âm không nhận ra được"
