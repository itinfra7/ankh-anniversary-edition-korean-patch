@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul

set "SCRIPT_DIR=%~dp0"
set "UNINSTALL_NAME=uninstall_korean_patch.cmd"
set "INTERACTIVE=1"
set "QUIET="
set "GAME_DIR="

if /I "%~2"=="/quiet" set "QUIET=1"
if defined QUIET set "INTERACTIVE="

if not "%~1"=="" set "GAME_DIR=%~1"
if not defined GAME_DIR if exist "%SCRIPT_DIR%bin\release\Ankh.exe" if exist "%SCRIPT_DIR%_ankh_korean_patch_backup\backup_complete.txt" set "GAME_DIR=%SCRIPT_DIR%"
if not defined GAME_DIR if exist "%ProgramFiles(x86)%\GOG Galaxy\Games\Ankh - Anniversary Edition\_ankh_korean_patch_backup\backup_complete.txt" set "GAME_DIR=%ProgramFiles(x86)%\GOG Galaxy\Games\Ankh - Anniversary Edition"
if not defined GAME_DIR if exist "%ProgramFiles%\GOG Galaxy\Games\Ankh - Anniversary Edition\_ankh_korean_patch_backup\backup_complete.txt" set "GAME_DIR=%ProgramFiles%\GOG Galaxy\Games\Ankh - Anniversary Edition"
if not defined GAME_DIR if exist "C:\GOG Games\Ankh - Anniversary Edition\_ankh_korean_patch_backup\backup_complete.txt" set "GAME_DIR=C:\GOG Games\Ankh - Anniversary Edition"

if not defined GAME_DIR (
    echo 한글 패치가 설치된 Ankh - Anniversary Edition 게임 폴더를 입력하십시오.
    echo.
    set /p "GAME_DIR=게임 설치 폴더: "
)

if not defined GAME_DIR goto :cancelled
set "GAME_DIR=%GAME_DIR:"=%"
for %%I in ("%GAME_DIR%") do set "GAME_DIR=%%~fI"

set "BACKUP_DIR=%GAME_DIR%\_ankh_korean_patch_backup"
set "INSTALLED_UNINSTALLER=%GAME_DIR%\%UNINSTALL_NAME%"

if not exist "%GAME_DIR%\bin\release\Ankh.exe" goto :invalid_game
if not exist "%BACKUP_DIR%\backup_complete.txt" goto :backup_missing
if not exist "%BACKUP_DIR%\files.txt" goto :backup_missing
if not exist "%BACKUP_DIR%\original_files.txt" goto :backup_missing
if not exist "%BACKUP_DIR%\added_files.txt" goto :backup_missing

for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\files.txt") do (
    call :validate_backup_file_entry "%%F"
    if errorlevel 1 goto :backup_missing
)
for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\original_files.txt") do (
    call :validate_original_list_entry "%%F"
    if errorlevel 1 goto :backup_missing
)
for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\added_files.txt") do (
    call :validate_added_list_entry "%%F"
    if errorlevel 1 goto :backup_missing
)

set "TASKLIST_FILE=%TEMP%\ankh_korean_patch_tasklist_%RANDOM%_%RANDOM%.tmp"
"%SystemRoot%\System32\tasklist.exe" /FI "IMAGENAME eq Ankh.exe" /NH > "%TASKLIST_FILE%" 2>nul
if errorlevel 1 (
    del /f /q "%TASKLIST_FILE%" >nul 2>&1
    goto :process_check_failed
)
set "ANKH_RUNNING="
"%SystemRoot%\System32\find.exe" /I "Ankh.exe" < "%TASKLIST_FILE%" >nul
if not errorlevel 1 set "ANKH_RUNNING=1"
del /f /q "%TASKLIST_FILE%" >nul 2>&1
if defined ANKH_RUNNING goto :game_running

if not defined QUIET (
    echo.
    echo 한글 패치 파일을 삭제하고 백업된 원본 파일을 복원합니다.
    echo 게임 폴더: "%GAME_DIR%"
    echo.
    "%SystemRoot%\System32\choice.exe" /C YN /N /M "계속하시겠습니까? [Y/N] "
    if errorlevel 2 goto :cancelled
)

echo 한글 패치 파일을 삭제하는 중입니다...
for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\files.txt") do (
    call :delete_one "%%F"
    if errorlevel 1 goto :restore_failed
)

echo 원본 파일을 복원하는 중입니다...
for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\original_files.txt") do (
    call :restore_one "%%F"
    if errorlevel 1 goto :restore_failed
)

for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\original_files.txt") do (
    "%SystemRoot%\System32\fc.exe" /b "%BACKUP_DIR%\originals\%%F" "%GAME_DIR%\%%F" >nul
    if errorlevel 1 goto :restore_failed
)

rmdir /s /q "%BACKUP_DIR%" >nul 2>&1
if exist "%BACKUP_DIR%" goto :cleanup_failed

echo.
echo Ankh - Anniversary Edition 한국어 패치 제거와 원본 복원이 완료되었습니다.
echo.
if defined INTERACTIVE pause

if /I "%~f0"=="%INSTALLED_UNINSTALLER%" goto :schedule_self_delete
if exist "%INSTALLED_UNINSTALLER%" del /f /q "%INSTALLED_UNINSTALLER%" >nul 2>&1
exit /b 0

:validate_relative_path
set "REL=%~1"
if not defined REL exit /b 1
if not "%REL:..=%"=="%REL%" exit /b 1
if not "%REL::=%"=="%REL%" exit /b 1
if /I "%REL:~0,4%"=="bin\" exit /b 0
if /I "%REL:~0,6%"=="media\" exit /b 0
exit /b 1

:validate_backup_file_entry
call :validate_relative_path "%~1"
if errorlevel 1 exit /b 1
set "REL=%~1"
set "HAS_ORIGINAL="
set "HAS_ADDED="
"%SystemRoot%\System32\findstr.exe" /X /L /C:"%REL%" "%BACKUP_DIR%\original_files.txt" >nul 2>&1
if not errorlevel 1 set "HAS_ORIGINAL=1"
"%SystemRoot%\System32\findstr.exe" /X /L /C:"%REL%" "%BACKUP_DIR%\added_files.txt" >nul 2>&1
if not errorlevel 1 set "HAS_ADDED=1"
if defined HAS_ORIGINAL if defined HAS_ADDED exit /b 1
if not defined HAS_ORIGINAL if not defined HAS_ADDED exit /b 1
if defined HAS_ORIGINAL if not exist "%BACKUP_DIR%\originals\%REL%" exit /b 1
exit /b 0

:validate_original_list_entry
call :validate_relative_path "%~1"
if errorlevel 1 exit /b 1
set "REL=%~1"
"%SystemRoot%\System32\findstr.exe" /X /L /C:"%REL%" "%BACKUP_DIR%\files.txt" >nul 2>&1
if errorlevel 1 exit /b 1
if not exist "%BACKUP_DIR%\originals\%REL%" exit /b 1
exit /b 0

:validate_added_list_entry
call :validate_relative_path "%~1"
if errorlevel 1 exit /b 1
set "REL=%~1"
"%SystemRoot%\System32\findstr.exe" /X /L /C:"%REL%" "%BACKUP_DIR%\files.txt" >nul 2>&1
if errorlevel 1 exit /b 1
exit /b 0

:delete_one
set "REL=%~1"
if not exist "%GAME_DIR%\%REL%" exit /b 0
"%SystemRoot%\System32\attrib.exe" -r -s -h "%GAME_DIR%\%REL%" >nul 2>&1
del /f /q "%GAME_DIR%\%REL%" >nul 2>&1
if exist "%GAME_DIR%\%REL%" exit /b 1
exit /b 0

:restore_one
set "REL=%~1"
for %%D in ("%GAME_DIR%\%REL%") do if not exist "%%~dpD" mkdir "%%~dpD" >nul 2>&1
if errorlevel 1 exit /b 1
copy /b /y "%BACKUP_DIR%\originals\%REL%" "%GAME_DIR%\%REL%" >nul
if errorlevel 1 exit /b 1
"%SystemRoot%\System32\fc.exe" /b "%BACKUP_DIR%\originals\%REL%" "%GAME_DIR%\%REL%" >nul
if errorlevel 1 exit /b 1
exit /b 0

:schedule_self_delete
(goto) 2>nul & del /f /q "%~f0"

:restore_failed
echo.
echo 원본 복원 중 오류가 발생했습니다. 백업 폴더는 보존되었습니다.
echo 게임과 관련 프로그램을 종료한 뒤 이 제거 배치를 다시 실행하십시오.
echo 백업 폴더: "%BACKUP_DIR%"
echo.
if defined INTERACTIVE pause
exit /b 1

:cleanup_failed
echo.
echo 원본 파일은 복원했지만 백업 폴더를 정리하지 못했습니다.
echo 직접 삭제할 폴더: "%BACKUP_DIR%"
echo.
if defined INTERACTIVE pause
exit /b 1

:invalid_game
echo.
echo 올바른 Ankh - Anniversary Edition 게임 설치 폴더가 아닙니다.
echo.
if defined INTERACTIVE pause
exit /b 1

:backup_missing
echo.
echo 자동 백업이 없거나 손상되어 안전하게 원본을 복원할 수 없습니다.
echo 백업 폴더: "%BACKUP_DIR%"
echo.
if defined INTERACTIVE pause
exit /b 1

:game_running
echo.
echo Ankh가 실행 중입니다. 게임을 완전히 종료한 뒤 다시 실행하십시오.
echo.
if defined INTERACTIVE pause
exit /b 1

:process_check_failed
echo.
echo 실행 중인 게임을 확인하지 못해 안전을 위해 제거를 중단했습니다.
echo.
if defined INTERACTIVE pause
exit /b 1

:cancelled
echo.
echo 제거가 취소되었습니다.
echo.
if defined INTERACTIVE pause
exit /b 1
