@echo off
cd /d "%~dp0"
set PORT=5173
set WIFI_URL=http://192.168.1.56:5173/

echo.
echo Server Makassar iPhone
echo.
echo JANGAN tutup jendela ini selama revisi.
echo Kalau jendela ini ditutup, server ikut mati.
echo.
if not exist "node_modules\vite\bin\vite.js" (
  echo Dependency belum ada. Jalankan dulu:
  echo   npm.cmd install
  echo.
  pause
  exit /b 1
)

echo 1. Tunggu sampai muncul tulisan:
echo      Local:   http://localhost:%PORT%/
echo      Network: %WIFI_URL%
echo.
echo 2. Baru buka di laptop:
echo   http://localhost:%PORT%/
echo.
echo Kalau masih layar putih, buka:
echo   http://localhost:%PORT%/clear-cache.html
echo.
echo 3. Untuk Safari iPhone, buka dulu:
echo   http://192.168.1.56:%PORT%/clear-cache.html
echo.
echo Setelah itu Safari akan pindah ke:
echo   %WIFI_URL%
echo.
start "" cmd /c "timeout /t 6 /nobreak >nul && start http://localhost:%PORT%/clear-cache.html"

:restart
echo.
echo [%date% %time%] Menyalakan server...
node node_modules\vite\bin\vite.js --host 0.0.0.0 --port %PORT%
echo.
echo [%date% %time%] Server berhenti. Restart otomatis dalam 3 detik...
timeout /t 3 /nobreak >nul
goto restart
