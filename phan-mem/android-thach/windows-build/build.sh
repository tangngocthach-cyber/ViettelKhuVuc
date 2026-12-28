#!/bin/bash
# Installer only. Input files are the public 2.0.5 Linux distribution and official Windows redistributables.
set -euo pipefail
root=$(pwd)
out="$root/dist"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out" "$work/win" "$work/linux"
src=AndroidThach-2.0.5-Linux-x64.tar.xz
echo "e9b72142046a78c1c15f6483d7205c3f1622dc77518e99113f8e9039cdc448da  $src" | sha256sum --check
tar -xJf "$src" -C "$work/linux" --no-same-owner
app="$work/linux/AndroidThach/app"
mv "$app/viewer" "$work/linux-viewer"
mkdir -p "$app/viewer"
cd "$work/win"
fetch(){
  curl --proto '=https' --proto-redir '=https' --fail --location --retry 3 --max-time 180 "$1" -o "$2"
}
fetch https://www.python.org/ftp/python/3.12.10/python-3.12.10-embed-amd64.zip python.zip
fetch https://www.python.org/ftp/python/3.12.10/amd64/tcltk.msi tcltk.msi
fetch https://github.com/Genymobile/scrcpy/releases/download/v5.2/scrcpy-win64-v5.2.zip scrcpy.zip
echo 'f5f70ed1f7fa09577f1b6d79743623bfd52f325c5e4d3c37eec6771d8234e0fa  scrcpy.zip' | sha256sum -c -
for f in scrcpy.exe scrcpy-server scrcpy.png disconnected.png LICENSE.txt SDL3.dll avcodec-63.dll avformat-63.dll avutil-61.dll swresample-7.dll libusb-1.0.dll;do
 unzip -qp scrcpy.zip "scrcpy-win64-v5.2/$f" > "$app/viewer/$f"
 test -s "$app/viewer/$f"
done
printf '%s\n' 'scrcpy 5.2 by Genymobile and contributors' 'https://github.com/Genymobile/scrcpy/releases/download/v5.2/scrcpy-win64-v5.2.zip' 'SHA-256 f5f70ed1f7fa09577f1b6d79743623bfd52f325c5e4d3c37eec6771d8234e0fa' 'https://github.com/Genymobile/scrcpy/tree/v5.2' 'For component notices and sources, see THIRD_PARTY.md in the app folder.' > "$app/viewer/SOURCE.txt"
PY_WIN_DEPS="$work/win"
cd "$root"
convert "$app/www/icon.png" -resize 125x125 -background '#7e001d' -gravity center -extent 164x314 -type truecolor BMP3:banner.bmp
convert "$app/www/icon.png" -resize 50x50 -background white -gravity east -extent 150x57 -type truecolor BMP3:header.bmp
rt="$work/runtime"
mkdir "$rt" "$work/tcl"
(
 cd "$PY_WIN_DEPS"
 echo '4acbed6dd1c744b0376e3b1cf57ce906f9dc9e95e68824584c8099a63025a3c3  python.zip
55c96ffad69b1c834aa52e11b9ce41637a178ba6ad6607e83956044834276e2a  tcltk.msi' | sha256sum -c -
 unzip -q python.zip -d "$rt"
 msiextract -C "$work/tcl" tcltk.msi > /dev/null
)
cp -R "$work/tcl/Lib/tkinter" "$work/tcl/DLLs/"* "$rt/"
mkdir "$rt/tcl"
cp -R "$work/tcl/tcl/"{tcl8,tcl8.6,tk8.6} "$rt/tcl/"
printf 'python312.zip\r\n.\r\n..\\app\r\n' > "$rt/python312._pth"
python3 - "$app" "$rt" >"$work/files.nsh" <<'PY'
from pathlib import Path
import sys
for base,name in zip(map(Path,sys.argv[1:]),('app','runtime')):
    for p in sorted(base.rglob('*'),reverse=True):
        command='RMDir' if p.is_dir() else 'Delete'
        print(command+' "$INSTDIR\\'+name+'\\'+str(p.relative_to(base)).replace('/','\\').replace('$','$$')+'"')
    print('RMDir "$INSTDIR\\'+name+'"')
PY
makensis -V2 -INPUTCHARSET UTF8 -DAPP="$app" -DRUNTIME="$rt" -DDEST="$out" -DMANIFEST="$work/files.nsh" "$root/installer.nsi"
cd "$out"
file=AndroidThach-2.0.5-Windows-x64.exe
7z t "$file"
7z x -y "$file" "-o$work/check" >/dev/null
for f in AndroidThach.ico AndroidThach.py engine.py screenview.py pc_install.py www/icon.png www/app.js www/style.css viewer/scrcpy.exe viewer/scrcpy-server; do
 cmp "$app/$f" "$work/check/app/$f"
done
python3 -B "$work/check/app/AndroidThach.py" --self-test
sha256sum "$file" > WINDOWS-SHA256.txt
