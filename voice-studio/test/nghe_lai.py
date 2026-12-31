"""Cho máy nhận dạng nghe lại các tệp đã tạo để kiểm phát âm tiếng Việt."""
import glob, sys
from faster_whisper import WhisperModel

m = WhisperModel("small", device="cpu", compute_type="int8")
can = ["xin chào", "quý khách", "bà con", "cửa hàng", "khu vực", "đăng ký"]
diem = {}
for f in sorted(glob.glob(sys.argv[1] + "/giong-*.wav")):
    text = " ".join(s.text for s in m.transcribe(f, language="vi")[0]).lower()
    ten = f.split("giong-")[1][:-4]
    diem[ten] = sum(t in text for t in can)
    print(f"Nghe lai {ten}: {diem[ten]}/{len(can)} | {text}")
assert diem["vais1000"] >= 3, "giọng mặc định phát âm không nhận ra được"
