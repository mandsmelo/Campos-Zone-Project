@echo off
cd /d "%~dp0"
where py >nul 2>nul
if errorlevel 1 (
    python -m venv .venv_ajuda
) else (
    py -3 -m venv .venv_ajuda
)
if errorlevel 1 goto erro
.venv_ajuda\Scripts\python.exe -m pip install -r requirements_ajuda.txt
if errorlevel 1 goto erro
echo.
echo Pronto. Execute INICIAR_AJUDA_RAPIDA.bat e mantenha a janela aberta.
pause
exit /b 0
:erro
echo Falha. Confira Python, conexao e a mensagem acima.
pause
exit /b 1
