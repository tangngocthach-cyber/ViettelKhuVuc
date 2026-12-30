#!/usr/bin/env python3
"""Inspect pinned installer bytes without executing them."""
import hashlib, json, re, subprocess, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parent
ANDROID="873362fff550e16ef1d0fb3d2988412fdef9216b"
PRO="31d6c779881b92937fab30672c3692bd9de85d43"
def git_bytes(ref,path):
    return subprocess.check_output(["git","show",ref+":"+path])
def main():
    manifest=json.loads((ROOT/"installers.json").read_text())
    report=[]
    for group,ref,folder in [("android_thach",ANDROID,"phan-mem/android-thach/"),("pro",PRO,"phan-mem/tep/")]:
        for item in manifest[group]:
            filename=item["file"]
            assert re.fullmatch(r"[A-Za-z0-9._-]+",filename)
            if filename=="AndroidThach-2.0.5-Windows-x64.exe":
                report.append({"file":filename,"status":"external-release","sha256":item["sha256"],"signature":"not-verified"})
                continue
            data=git_bytes(ref,folder+filename)
            digest=hashlib.sha256(data).hexdigest()
            if item.get("sha256"): assert digest==item["sha256"], filename+" SHA-256 mismatch"
            if filename.endswith((".apk",".zip")): assert data.startswith(b"PK"),filename
            elif filename.endswith(".exe"): assert data.startswith(b"MZ"),filename
            elif filename.endswith(".deb"): assert data.startswith(b"!<arch>"),filename
            elif filename.endswith(".tar.xz"): assert data.startswith(b"\xfd7zXZ\x00"),filename
            report.append({"file":filename,"bytes":len(data),"sha256":digest,"signature":"not-verified"})
    print(json.dumps({"installers":report,"missing":manifest["missing"]},ensure_ascii=False,indent=2))
if __name__=="__main__": main()
