@echo off
setlocal
cd /d "%~dp0"
if not exist .venv_ajuda\Scripts\python.exe (
    echo Execute PREPARAR_AJUDA_RAPIDA.bat primeiro.
    pause
    exit /b 1
)
set "CAMPUS_SOMENTE_CONTEXTO=1"
echo Guia contextual local em http://127.0.0.1:8000
.venv_ajuda\Scripts\python.exe -m uvicorn api.servidor:app --host 127.0.0.1 --port 8000
pause
