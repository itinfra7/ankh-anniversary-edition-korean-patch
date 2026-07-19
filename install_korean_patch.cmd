@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul

set "PATCH_VERSION=1.2.1"
set "SCRIPT_DIR=%~dp0"
set "PATCH_ROOT=%SCRIPT_DIR%patch_files"
set "MANIFEST=%SCRIPT_DIR%patch_files_manifest.txt"
set "UNINSTALL_SOURCE=%SCRIPT_DIR%uninstall_korean_patch.cmd"
set "UNINSTALL_NAME=uninstall_korean_patch.cmd"
set "INTERACTIVE="
set "GAME_DIR="

if "%~1"=="" set "INTERACTIVE=1"

if not exist "%MANIFEST%" goto :source_missing
if not exist "%UNINSTALL_SOURCE%" goto :source_missing
if not exist "%PATCH_ROOT%\bin\release\Ankh.exe" goto :source_missing
if not exist "%PATCH_ROOT%\media\ankhEnglishStringTable.bin" goto :source_missing

for /f "usebackq eol=; delims=" %%F in ("%MANIFEST%") do (
    call :validate_relative_path "%%F"
    if errorlevel 1 goto :source_missing
    if not exist "%PATCH_ROOT%\%%F" goto :source_missing
)

if not "%~1"=="" set "GAME_DIR=%~1"

if not defined GAME_DIR if exist "%ProgramFiles(x86)%\GOG Galaxy\Games\Ankh - Anniversary Edition\bin\release\Ankh.exe" set "GAME_DIR=%ProgramFiles(x86)%\GOG Galaxy\Games\Ankh - Anniversary Edition"
if not defined GAME_DIR if exist "%ProgramFiles%\GOG Galaxy\Games\Ankh - Anniversary Edition\bin\release\Ankh.exe" set "GAME_DIR=%ProgramFiles%\GOG Galaxy\Games\Ankh - Anniversary Edition"
if not defined GAME_DIR if exist "C:\GOG Games\Ankh - Anniversary Edition\bin\release\Ankh.exe" set "GAME_DIR=C:\GOG Games\Ankh - Anniversary Edition"

if not defined GAME_DIR (
    echo Ankh - Anniversary Edition 게임 설치 폴더를 입력하십시오.
    echo bin 폴더와 media 폴더가 들어 있는 최상위 폴더입니다.
    echo 예: C:\GOG Games\Ankh - Anniversary Edition
    echo.
    set /p "GAME_DIR=게임 설치 폴더: "
)

if not defined GAME_DIR goto :cancelled
set "GAME_DIR=%GAME_DIR:"=%"
for %%I in ("%GAME_DIR%") do set "GAME_DIR=%%~fI"

if not exist "%GAME_DIR%\bin\release\Ankh.exe" goto :invalid_game
if not exist "%GAME_DIR%\media\ankhEnglishStringTable.bin" goto :invalid_game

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

set "BACKUP_DIR=%GAME_DIR%\_ankh_korean_patch_backup"
set "STAGING_DIR=%GAME_DIR%\_ankh_korean_patch_backup.staging"
set "INSTALLED_UNINSTALLER=%GAME_DIR%\%UNINSTALL_NAME%"

if exist "%BACKUP_DIR%" goto :validate_existing_backup
if exist "%INSTALLED_UNINSTALLER%" goto :uninstaller_collision

if exist "%STAGING_DIR%" rmdir /s /q "%STAGING_DIR%" >nul 2>&1
mkdir "%STAGING_DIR%\originals" >nul 2>&1
if errorlevel 1 goto :backup_failed

copy /b /y "%MANIFEST%" "%STAGING_DIR%\files.txt" >nul
if errorlevel 1 goto :backup_failed
type nul > "%STAGING_DIR%\original_files.txt"
type nul > "%STAGING_DIR%\added_files.txt"

echo 원본 파일을 백업하는 중입니다...
for /f "usebackq eol=; delims=" %%F in ("%MANIFEST%") do (
    call :backup_one "%%F"
    if errorlevel 1 goto :backup_failed
)

> "%STAGING_DIR%\backup_complete.txt" echo ANKH_KOREAN_PATCH_BACKUP_V1
> "%STAGING_DIR%\created_by_version.txt" echo %PATCH_VERSION%
move /y "%STAGING_DIR%" "%BACKUP_DIR%" >nul
if errorlevel 1 goto :backup_failed
goto :install

:validate_existing_backup
if not exist "%BACKUP_DIR%\backup_complete.txt" goto :invalid_backup
if not exist "%BACKUP_DIR%\files.txt" goto :invalid_backup
if not exist "%BACKUP_DIR%\original_files.txt" goto :invalid_backup
if not exist "%BACKUP_DIR%\added_files.txt" goto :invalid_backup
"%SystemRoot%\System32\fc.exe" /b "%MANIFEST%" "%BACKUP_DIR%\files.txt" >nul
if errorlevel 1 goto :incompatible_backup
for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\files.txt") do (
    call :validate_backup_file_entry "%%F"
    if errorlevel 1 goto :invalid_backup
)
for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\original_files.txt") do (
    call :validate_original_list_entry "%%F"
    if errorlevel 1 goto :invalid_backup
)
for /f "usebackq eol=; delims=" %%F in ("%BACKUP_DIR%\added_files.txt") do (
    call :validate_added_list_entry "%%F"
    if errorlevel 1 goto :invalid_backup
)

:install
echo 한글 패치를 설치하는 중입니다...
for /f "usebackq eol=; delims=" %%F in ("%MANIFEST%") do (
    call :install_one "%%F"
    if errorlevel 1 goto :install_failed
)

if /I not "%UNINSTALL_SOURCE%"=="%INSTALLED_UNINSTALLER%" (
    copy /b /y "%UNINSTALL_SOURCE%" "%INSTALLED_UNINSTALLER%" >nul
    if errorlevel 1 goto :install_failed
    "%SystemRoot%\System32\fc.exe" /b "%UNINSTALL_SOURCE%" "%INSTALLED_UNINSTALLER%" >nul
    if errorlevel 1 goto :install_failed
)

> "%BACKUP_DIR%\installed_version.txt" echo %PATCH_VERSION%

echo.
echo Ankh - Anniversary Edition 한국어 패치 설치가 완료되었습니다.
echo 원본 백업: "%BACKUP_DIR%"
echo 제거 파일: "%INSTALLED_UNINSTALLER%"
echo.
if defined INTERACTIVE pause
exit /b 0

:backup_one
set "REL=%~1"
if not exist "%GAME_DIR%\%REL%" (
    >> "%STAGING_DIR%\added_files.txt" echo %REL%
    exit /b 0
)
for %%D in ("%STAGING_DIR%\originals\%REL%") do if not exist "%%~dpD" mkdir "%%~dpD" >nul 2>&1
if errorlevel 1 exit /b 1
copy /b /y "%GAME_DIR%\%REL%" "%STAGING_DIR%\originals\%REL%" >nul
if errorlevel 1 exit /b 1
"%SystemRoot%\System32\fc.exe" /b "%GAME_DIR%\%REL%" "%STAGING_DIR%\originals\%REL%" >nul
if errorlevel 1 exit /b 1
>> "%STAGING_DIR%\original_files.txt" echo %REL%
exit /b 0

:install_one
set "REL=%~1"
for %%D in ("%GAME_DIR%\%REL%") do if not exist "%%~dpD" mkdir "%%~dpD" >nul 2>&1
if errorlevel 1 exit /b 1
"%SystemRoot%\System32\attrib.exe" -r "%GAME_DIR%\%REL%" >nul 2>&1
copy /b /y "%PATCH_ROOT%\%REL%" "%GAME_DIR%\%REL%" >nul
if errorlevel 1 exit /b 1
"%SystemRoot%\System32\fc.exe" /b "%PATCH_ROOT%\%REL%" "%GAME_DIR%\%REL%" >nul
if errorlevel 1 exit /b 1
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

:install_failed
echo.
echo 설치 중 오류가 발생했습니다. 백업한 원본으로 자동 복구합니다.
call "%UNINSTALL_SOURCE%" "%GAME_DIR%" /quiet
if errorlevel 1 (
    echo 자동 복구를 완료하지 못했습니다. 백업 폴더를 삭제하지 말고 제거 배치를 다시 실행하십시오.
) else (
    echo 원본 파일 복구가 완료되었습니다.
)
echo.
if defined INTERACTIVE pause
exit /b 1

:backup_failed
if exist "%STAGING_DIR%" rmdir /s /q "%STAGING_DIR%" >nul 2>&1
echo.
echo 원본 파일을 백업하지 못해 설치를 중단했습니다. 게임 파일은 변경하지 않았습니다.
echo.
if defined INTERACTIVE pause
exit /b 1

:source_missing
echo.
echo 배포 파일이 없거나 손상되었습니다. 압축 파일을 다시 푼 뒤 실행하십시오.
echo.
if defined INTERACTIVE pause
exit /b 1

:invalid_game
echo.
echo 올바른 Ankh - Anniversary Edition 게임 설치 폴더가 아닙니다.
echo bin\release\Ankh.exe가 들어 있는 최상위 폴더를 지정하십시오.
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
echo 실행 중인 게임을 확인하지 못해 안전을 위해 설치를 중단했습니다.
echo.
if defined INTERACTIVE pause
exit /b 1

:invalid_backup
echo.
echo 기존 백업 폴더가 불완전하거나 손상되어 설치를 중단했습니다.
echo 백업 폴더: "%BACKUP_DIR%"
echo.
if defined INTERACTIVE pause
exit /b 1

:incompatible_backup
echo.
echo 다른 버전의 한글 패치 백업이 있습니다. 기존 패치를 먼저 제거한 뒤 설치하십시오.
echo.
if defined INTERACTIVE pause
exit /b 1

:uninstaller_collision
echo.
echo 게임 폴더에 같은 이름의 파일이 이미 있어 설치를 중단했습니다.
echo 파일: "%INSTALLED_UNINSTALLER%"
echo.
if defined INTERACTIVE pause
exit /b 1

:cancelled
echo.
echo 설치가 취소되었습니다.
echo.
if defined INTERACTIVE pause
exit /b 1
