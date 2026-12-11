@echo off
rem Double-click: runs API fixes (pack 1, budget $20). Other packs: run_fixes.bat --packs 2,3,4 --budget 40
cd /d "%~dp0\..\.."
set PYTHONUTF8=1
set PY=
python --version >nul 2>nul && set PY=python
if not defined PY py -3 --version >nul 2>nul && set PY=py -3
if not defined PY (echo Python not found. Install Python 3 from python.org and check "Add to PATH". & pause & exit /b 1)
if not defined NOAH_API_KEY (echo NOAH_API_KEY is not set. & pause & exit /b 1)
%PY% -m pip install -q -U anthropic
if "%~1"=="" (%PY% tools\api\fix_with_claude.py --tasks tools\api\tasks\fable_2026_12_11.md --packs 1 --budget 20) else (%PY% tools\api\fix_with_claude.py --tasks tools\api\tasks\fable_2026_12_11.md %*)
echo.
echo Finished. Report: api_runs\
pause
