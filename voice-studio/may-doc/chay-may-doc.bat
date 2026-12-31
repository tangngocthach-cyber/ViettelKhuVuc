@echo off
chcp 65001 >nul
cd /d "%~dp0"
if not exist venv py -3 -m venv venv || goto loi
call venv\Scripts\activate.bat
python -m pip install -q --upgrade pip vieneu numpy || goto loi
python may_doc.py
pause
exit /b
:loi
echo Khong cai duoc. Hay cai Python 3.10 tro len tu python.org roi chay lai.
pause
