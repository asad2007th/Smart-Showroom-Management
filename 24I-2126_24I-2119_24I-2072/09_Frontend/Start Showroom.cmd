@echo off
setlocal
pushd "%~dp0" || exit /b 1

set "showroom_python=python"
if exist "..\.venv\Scripts\python.exe" (
    set "showroom_python=..\.venv\Scripts\python.exe"
    goto check_packages
)
where python >nul 2>&1
if errorlevel 1 (
    echo Python was not found. See the setup steps in the project README.
    pause
    exit /b 1
)

:check_packages
"%showroom_python%" -B -c "import flask, pyodbc, argon2" >nul 2>&1
if errorlevel 1 (
    echo The Python app packages are missing. See step 4 in the project README.
    pause
    exit /b 1
)

"%showroom_python%" -B app.py --open
set "result=%errorlevel%"
popd
if not "%result%"=="0" pause
exit /b %result%
