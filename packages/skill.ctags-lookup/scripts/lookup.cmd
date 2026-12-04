@echo off
setlocal enabledelayedexpansion
REM ctags-lookup using rg + jq
REM Usage:
REM   lookup.cmd --name "Dispose"
REM   lookup.cmd --name "Dispose" --tags-file C:\path\to\tags

set "SCRIPT_DIR=%~dp0"
set "TAGS_FILE="
set "NAME="
set "AUTO_GENERATE="

:parse_args
if "%~1"=="" goto :validate
if /i "%~1"=="--name" (
    set "NAME=%~2"
    shift & shift
    goto :parse_args
)
if /i "%~1"=="--tags-file" (
    set "TAGS_FILE=%~2"
    shift & shift
    goto :parse_args
)
if /i "%~1"=="--generate" (
    set "AUTO_GENERATE=1"
    shift
    goto :parse_args
)
echo Error: Unknown argument: %~1 >&2
exit /b 1

:validate
if not defined TAGS_FILE (
    if exist "tags" (
        set "TAGS_FILE=tags"
    ) else (
        set "TAGS_FILE=%SCRIPT_DIR%tags"
    )
)

if not defined NAME (
    echo Error: --name is required >&2
    exit /b 1
)

if not exist "%TAGS_FILE%" (
    if defined AUTO_GENERATE (
        where ctags >nul 2>&1
        if not errorlevel 1 (
            echo Tags file "%TAGS_FILE%" not found. Generating via ctags... >&2
            for %%I in ("%TAGS_FILE%") do if not exist "%%~dpI" mkdir "%%~dpI"
            ctags -R --fields=+lKn --extras=+f -o "%TAGS_FILE%" .
        ) else (
            echo Error: ctags not found on PATH for auto-generation. >&2
            exit /b 1
        )
    ) else (
        echo Error: tags file not found: %TAGS_FILE% ^(use --generate to auto-generate with ctags^) >&2
        exit /b 1
    )
)

where rg >nul 2>&1
if errorlevel 1 (
    echo Error: ripgrep ^(rg^) not found on PATH. >&2
    exit /b 1
)

where jq >nul 2>&1
if errorlevel 1 (
    echo Error: jq not found on PATH. >&2
    exit /b 1
)

REM Build rg pattern
set "RG_PATTERN=^%NAME%	"

REM Set env var for jq filter to do exact-name post-filtering
set "CTAGS_EXACT_NAME=%NAME%"

REM Run pipeline. rg exit code 1 = no matches, jq will output []
rg --no-filename --no-line-number -e "%RG_PATTERN%" "%TAGS_FILE%" 2>nul | jq -nMRf "%SCRIPT_DIR%parse-ctags.jq"
if errorlevel 2 (
    echo []
)

endlocal
