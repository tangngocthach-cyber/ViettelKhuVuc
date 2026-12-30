#!/usr/bin/env python3
"""Check deployed files before applying the staged web package. No files are modified."""
import argparse, hashlib, json
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('webroot',type=Path)
a=p.parse_args()
m=json.loads((Path(__file__).resolve().parent/'web-base-sha256.json').read_text())
ok=True
for name,expected in m.items():
    if name=='source': continue
    path=a.webroot/name
    actual=hashlib.sha256(path.read_bytes()).hexdigest() if path.is_file() else 'missing'
    print(name, 'OK' if actual==expected else 'CONFLICT',actual)
    ok=ok and actual==expected
raise SystemExit(0 if ok else 1)
