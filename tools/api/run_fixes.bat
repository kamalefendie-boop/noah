@echo off
rem Double-click: runs API fixes. Arguments: from the command line, else first line of tools\api\next_args.txt, else --packs 1 --budget 20
cd /d "%~dp0\..\.."
set PYTHONUTF8=1
set PY=
python --version >nul 2>nul && set PY=python
if not defined PY py -3 --version >nul 2>nul && set PY=py -3
if not defined PY (echo Python not found. Install Python 3 from python.org and check "Add to PATH". & pause & exit /b 1)
if not defined NOAH_API_KEY (echo NOAH_API_KEY is not set. & pause & exit /b 1)
%PY% -m pip install -q -U anthropic
set ARGS=--packs 1 --budget 20
if exist tools\api\next_args.txt set /p ARGS=<tools\api\next_args.txt
if not "%~1"=="" set ARGS=%*
echo Args: %ARGS%
%PY% tools\api\fix_with_claude.py --tasks tools\api\tasks\fable_2026_12_11.md %ARGS%
echo.
echo Finished. Report: api_runs\
pause
