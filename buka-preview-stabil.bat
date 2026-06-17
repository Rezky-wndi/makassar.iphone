@echo off
cd /d "%~dp0"
set PORT=4173
set WIFI_URL=http://192.168.1.56:4173/

echo.
echo Preview stabil Makassar iPhone
echo.
echo Ini lebih stabil dari dev server, tapi perlu build ulang setelah revisi.
echo Jangan tutup jendela ini selama dipakai.
echo.
echo Membuat build terbaru...
call npm.cmd run build
if errorlevel 1 (
  echo.
  echo Build gagal. Perbaiki error di atas dulu.
  pause
  exit /b 1
)

echo.
echo Untuk laptop:
echo   http://localhost:%PORT%/
echo.
echo Untuk Safari iPhone:
echo   %WIFI_URL%
echo.
start "" cmd /c "timeout /t 4 /nobreak >nul && start http://localhost:%PORT%/"

:restart
echo.
echo [%date% %time%] Menyalakan preview...
node node_modules\vite\bin\vite.js preview --host 0.0.0.0 --port %PORT%
echo.
echo [%date% %time%] Preview berhenti. Restart otomatis dalam 3 detik...
timeout /t 3 /nobreak >nul
goto restart
