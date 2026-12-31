"""Cho máy nhận dạng nghe lại các tệp đã tạo để kiểm phát âm tiếng Việt."""
import glob, sys, wave
import numpy as np
from faster_whisper import WhisperModel

m = WhisperModel("small", device="cpu", compute_type="int8")
def doc_wav(f):
    """Tự đọc WAV rồi đổi về 16 kHz, khỏi phụ thuộc bộ giải mã của faster-whisper."""
    with wave.open(f) as w:
        rate = w.getframerate()
        a = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float32) / 32768
    n = int(len(a) * 16000 / rate)
    return np.interp(np.arange(n) * rate / 16000, np.arange(len(a)), a).astype(np.float32)


can = ["xin chào", "quý khách", "bà con", "cửa hàng", "khu vực", "đăng ký"]
diem = {}
for f in sorted(glob.glob(sys.argv[1] + "/giong-*.wav")):
    text = " ".join(s.text for s in m.transcribe(doc_wav(f), language="vi")[0]).lower()
    ten = f.split("giong-")[1][:-4]
    diem[ten] = sum(t in text for t in can)
    print(f"Nghe lai {ten}: {diem[ten]}/{len(can)} | {text}")
assert diem["vais1000"] >= 3, "giọng mặc định phát âm không nhận ra được"
