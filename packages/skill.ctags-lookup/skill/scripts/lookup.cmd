@echo off
setlocal
REM ctags-lookup using rg + jq
REM Usage:
REM   lookup.cmd --name "Dispose"
REM   lookup.cmd --generate
REM   lookup.cmd --generate --name "Dispose"

set "SCRIPT_DIR=%~dp0"
set "TAGS_FILE="
set "ROOT_DIR=."
set "NAME="
set "MATCH_MODE=exact"
set "IGNORE_CASE=0"
set "KIND_FILTER="
set "LIMIT=0"
set "AUTO_GENERATE="
set "REGENERATE="

:parse_args
if "%~1"=="" goto :validate
if /i "%~1"=="--name" goto :opt_name
if /i "%~1"=="--prefix" goto :opt_prefix
if /i "%~1"=="-i" goto :opt_icase
if /i "%~1"=="--ignore-case" goto :opt_icase
if /i "%~1"=="--kind" goto :opt_kind
if /i "%~1"=="--tags-file" goto :opt_tags_file
if /i "%~1"=="--root" goto :opt_root
if /i "%~1"=="--generate" goto :opt_generate
if /i "%~1"=="--regenerate" goto :opt_regenerate
if /i "%~1"=="--limit" goto :opt_limit
if /i "%~1"=="-h" goto :usage
if /i "%~1"=="--help" goto :usage
echo Error: Unknown argument: %~1 ^(use --help for usage^) >&2
exit /b 1

:opt_name
if "%~2"=="" goto :missing_val
set "NAME=%~2"
shift & shift
goto :parse_args

:opt_prefix
set "MATCH_MODE=prefix"
shift
goto :parse_args

:opt_icase
set "IGNORE_CASE=1"
shift
goto :parse_args

:opt_kind
if "%~2"=="" goto :missing_val
set "KIND_FILTER=%~2"
shift & shift
goto :parse_args

:opt_tags_file
if "%~2"=="" goto :missing_val
set "TAGS_FILE=%~2"
shift & shift
goto :parse_args

:opt_root
if "%~2"=="" goto :missing_val
set "ROOT_DIR=%~2"
shift & shift
goto :parse_args

:opt_generate
set "AUTO_GENERATE=1"
shift
goto :parse_args

:opt_regenerate
set "REGENERATE=1"
set "AUTO_GENERATE=1"
shift
goto :parse_args

:opt_limit
if "%~2"=="" goto :missing_val
echo(%~2| findstr /r "^[1-9][0-9]*$" >nul
if errorlevel 1 goto :invalid_limit
set "LIMIT=%~2"
shift & shift
goto :parse_args

:missing_val
echo Error: %~1 requires a value >&2
exit /b 1

:invalid_limit
echo Error: --limit must be a positive integer >&2
exit /b 1

:usage
echo Usage: lookup.cmd [OPTIONS]
echo.
echo Search symbol definitions in a Universal Ctags tags file, or generate one.
echo.
echo Options:
echo   --name ^<symbol^>       Symbol name to look up ^(required unless --generate/--regenerate^)
echo   --prefix              Match symbols starting with --name ^(default: exact match^)
echo   -i, --ignore-case     Case-insensitive symbol matching
echo   --kind ^<kind^>         Filter by symbol kind ^(e.g. class, method, function, field^)
echo   --tags-file ^<path^>    Path to tags file ^(default: search .\tags up to repo root^)
echo   --root ^<dir^>          Directory to index/search from ^(default: .^)
echo   --generate            Generate tags file if missing ^(can run with or without --name^)
echo   --regenerate          Force ^(re^)generation of tags file even if it exists
echo   --limit ^<n^>           Maximum number of results to return
echo   -h, --help            Show this help message
exit /b 0

:validate
if not exist "%ROOT_DIR%\" (
    echo Error: --root directory not found: %ROOT_DIR% >&2
    exit /b 1
)

if not defined NAME if not defined AUTO_GENERATE (
    echo Error: --name is required ^(or pass --generate / --regenerate to build tags^) >&2
    exit /b 1
)

REM Resolve default tags file without ever falling back to %SCRIPT_DIR%tags
if defined TAGS_FILE goto :tags_resolved
for %%I in ("%ROOT_DIR%") do set "SEARCH_DIR=%%~fI"
if defined AUTO_GENERATE (
    call :join_tags "%SEARCH_DIR%"
    goto :tags_resolved
)

:find_tags_loop
call :join_tags "%SEARCH_DIR%"
if exist "%TAGS_FILE%" if not exist "%TAGS_FILE%\" goto :tags_resolved
if exist "%SEARCH_DIR%\.git" goto :tags_not_found
for %%I in ("%SEARCH_DIR%\..") do set "PARENT_DIR=%%~fI"
if /i "%PARENT_DIR%"=="%SEARCH_DIR%" goto :tags_not_found
set "SEARCH_DIR=%PARENT_DIR%"
goto :find_tags_loop

:tags_not_found
for %%I in ("%ROOT_DIR%") do set "ROOT_ABS=%%~fI"
call :join_tags "%ROOT_ABS%"
goto :tags_resolved

:join_tags
set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" (
    set "TAGS_FILE=%BASE_DIR%tags"
) else (
    set "TAGS_FILE=%BASE_DIR%\tags"
)
exit /b 0

:tags_resolved
if defined REGENERATE (
    call :generate_tags
    if errorlevel 1 exit /b 1
    goto :after_generate
)
if exist "%TAGS_FILE%" goto :after_generate
if defined AUTO_GENERATE (
    call :generate_tags
    if errorlevel 1 exit /b 1
    goto :after_generate
)
echo Error: tags file not found: %TAGS_FILE% ^(pass --generate or run: ctags -R --fields=+lKnZ --extras=+f -o "%TAGS_FILE%" "%ROOT_DIR%"^) >&2
exit /b 1

:after_generate
REM Generate-only mode when --name was not supplied
if not defined NAME (
    echo Tags ready: %TAGS_FILE% >&2
    exit /b 0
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

set "RG_CASE="
if "%IGNORE_CASE%"=="1" set "RG_CASE=-i"

REM Use fast anchored regex for simple identifiers; fixed-string search otherwise to avoid regex injection
set "CHECK_NAME=%NAME:"=%"
echo("%CHECK_NAME%"| findstr /r "^\"[A-Za-z0-9_][A-Za-z0-9_]*\"$" >nul
if not errorlevel 1 goto :rg_regex
set "RG_FLAG=-F"
if "%MATCH_MODE%"=="prefix" (
    set "RG_PATTERN=%NAME%"
) else (
    set "RG_PATTERN=%NAME%	"
)
goto :run_search

:rg_regex
set "RG_FLAG=-e"
if "%MATCH_MODE%"=="prefix" (
    set "RG_PATTERN=^%NAME%"
) else (
    set "RG_PATTERN=^%NAME%	"
)

:run_search
set "CTAGS_QUERY_NAME=%NAME%"
set "CTAGS_MATCH_MODE=%MATCH_MODE%"
set "CTAGS_IGNORE_CASE=%IGNORE_CASE%"
set "CTAGS_KIND=%KIND_FILTER%"
set "CTAGS_LIMIT=%LIMIT%"

rg --no-filename --no-line-number %RG_CASE% %RG_FLAG% "%RG_PATTERN%" "%TAGS_FILE%" 2>nul | jq -nMRf "%SCRIPT_DIR%parse-ctags.jq"
set "JQ_EXIT=%errorlevel%"
endlocal & exit /b %JQ_EXIT%

:generate_tags
where ctags >nul 2>&1
if errorlevel 1 (
    echo Error: ctags not found on PATH. Install Universal Ctags to generate tags. >&2
    exit /b 1
)
ctags --version 2>&1 | findstr /c:"Universal Ctags" >nul
if errorlevel 1 (
    echo Error: Universal Ctags is required ^(found incompatible ctags^). >&2
    exit /b 1
)
echo Generating tags file "%TAGS_FILE%" from "%ROOT_DIR%"... >&2
for %%I in ("%TAGS_FILE%") do if not exist "%%~dpI" mkdir "%%~dpI"
ctags -R --fields=+lKnZ --extras=+f --exclude=.git --exclude=node_modules --exclude=bin --exclude=obj --exclude=dist --exclude=build --exclude=target --exclude=.venv --exclude=__pycache__ -o "%TAGS_FILE%" "%ROOT_DIR%"
if errorlevel 1 (
    echo Error: ctags failed to generate "%TAGS_FILE%". >&2
    exit /b 1
)
exit /b 0
