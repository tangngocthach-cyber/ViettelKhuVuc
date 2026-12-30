#!/usr/bin/env python3
"""Collect native signature metadata without installing or running packages."""
import json, os, platform, subprocess, sys, tempfile, zipfile
from pathlib import Path
ANDROID="873362fff550e16ef1d0fb3d2988412fdef9216b"
PRO="31d6c779881b92937fab30672c3692bd9de85d43"
def run(args):
    p=subprocess.run(args, capture_output=True,text=True,timeout=90)
    return {"exit_code":p.returncode,"output":(p.stdout+p.stderr)[-6000:]}
def extract(ref,path,dest):
    with dest.open("wb") as f:
        subprocess.run(["git","show",ref+":"+path],stdout=f,check=True)
def main():
    system=platform.system()
    results=[]
    with tempfile.TemporaryDirectory() as td:
        root=Path(td)
        if system=="Windows":
            for name in ["ThachLinkPro-1.0.0-beta.2-Windows-x64-Setup.exe","ThachMediaPro-1.0.0-beta.2-Windows-x64-Setup.exe"]:
                p=root/name
                extract(PRO,"phan-mem/tep/"+name,p)
                env=dict(os.environ,AUDIT_FILE=str(p))
                r=subprocess.run(["powershell","-NoProfile","-Command","Get-AuthenticodeSignature -LiteralPath $env:AUDIT_FILE | Select-Object Status,StatusMessage,SignerCertificate,TimeStamperCertificate | ConvertTo-Json -Depth 4"],env=env,capture_output=True,text=True,timeout=90)
                results.append({"file":name,"exit_code":r.returncode,"output":r.stdout+r.stderr})
        elif system=="Darwin":
            for chip in ["AppleSilicon","Intel"]:
                name="AndroidThach-2.0.5-macOS-"+chip+".zip"
                p=root/name
                extract(ANDROID,"phan-mem/android-thach/"+name,p)
                with zipfile.ZipFile(p) as z:
                    for m in z.infolist():
                        path=Path(m.filename)
                        if path.is_absolute() or ".." in path.parts: raise ValueError("Unsafe archive path")
                dest=root/chip
                dest.mkdir()
                subprocess.run(["ditto","-x","-k",str(p),str(dest)],check=True)
                apps=list(dest.glob("*.app"))
                for app in apps:
                    results.append({"file":name,"codesign":run(["codesign","--verify","--deep","--strict","--verbose=2",str(app)]),"assessment":run(["spctl","--assess","--type","execute","--verbose=2",str(app)])})
                if not apps: results.append({"file":name,"status":"app-not-found"})
        elif system=="Linux":
            candidates=list(Path(os.environ.get("ANDROID_HOME","/nonexistent")).glob("build-tools/*/apksigner"))
            if not candidates: raise RuntimeError("Android SDK apksigner is required")
            signer=sorted(candidates)[-1]
            for ref,path in [(ANDROID,"phan-mem/android-thach/AndroidThach-2.0.4.apk"),(PRO,"phan-mem/tep/ThachLinkPro-1.0.0-beta.2-Android.apk")]:
                p=root/Path(path).name
                extract(ref,path,p)
                results.append({"file":p.name,"apksigner":run([str(signer),"verify","--verbose","--print-certs",str(p)])})
        else: raise RuntimeError("Unsupported platform")
    print(json.dumps({"platform":system,"results":results,"acceptance":"requires-review"},ensure_ascii=False,indent=2))
if __name__=="__main__": main()
