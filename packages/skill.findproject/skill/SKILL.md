---
name: findproject
description: Finds the .csproj project that owns a given C# (.cs) source file using the findproject dotnet CLI tool. Use when locating, building, or testing the project that contains a specific .cs file, when resolving a file to its nearest project, or when the user mentions findproject, csproj lookup, or a file's owning project. Don't use it for .vbproj or .fsproj projects, for non-.NET languages, or for resolving a project to its solution (.sln).
---

# Finding the owning .csproj for a C# file

`findproject` is a .NET global CLI tool that, given a path to a C# source file,
prints the absolute path of the **nearest** `.csproj` that owns it by walking up
the directory tree.

## When to use & fallbacks

Use `findproject` first whenever you need to resolve the `.csproj` that owns a
`.cs` file — to locate, build, restore, or run that project.

Fall back to inspecting nearby `.csproj` / `.sln` files when:
- `findproject` returns empty (e.g., multiple `.csproj` files in the same
  directory, or the file is outside any project directory),
- The file may be a linked/shared file (`<Compile Include="..." />`),
- You need a separate test project (`*.Tests.csproj`) that tests a library file
  rather than the library `.csproj` itself, or
- `findproject` cannot be installed or run in the current environment.

## Prerequisite

The `findproject` command must be on `PATH`. If it is missing (requires the
.NET SDK, NuGet access, and `~/.dotnet/tools` / `%USERPROFILE%\.dotnet\tools`
on `PATH`):

```bash
dotnet tool install --global findproject
```

## Quick start (close stdin in agent/piped shells)

`findproject` reads stdin when input is redirected and **will hang indefinitely**
in non-interactive agent runners or piped shells unless stdin receives EOF.
Always redirect or close stdin when passing CLI arguments (`< /dev/null` on
Unix/Git Bash, `< NUL` on `cmd.exe`, or `"" | findproject ...` in PowerShell).

Also verify the `.cs` file exists before calling `findproject <file.cs>`: if the
argument does not exist or does not end in `.cs`, `findproject` silently falls
back to resolving the current working directory instead of failing.

```bash
# Bash (verify file exists and close stdin)
test -f "$file" && findproject "$file" < /dev/null
# -> .../src/Common/Commands.Common/Commands.Common.csproj
```

## Detecting success (important)

The exit code is **always `0`**, even when nothing is found. Do not branch on
the exit code — capture stdout and check whether it is empty.

**Bash:**
```bash
proj=$(test -f "$file" && findproject "$file" < /dev/null)
if [ -n "$proj" ]; then echo "Owns: $proj"; else echo "No project found"; fi
```

**PowerShell:**
```powershell
$proj = if (Test-Path -LiteralPath $file -PathType Leaf) { "" | findproject $file }
if ($proj) { "Owns: $proj" } else { "No project found" }
```

**Windows `cmd.exe`:**
```bat
@echo off
set "proj="
if exist "path\to\File.cs" (
    for /f "delims=" %%i in ('findproject "path\to\File.cs" ^< NUL') do set "proj=%%i"
)
if not defined proj echo No project found
if defined proj echo Owns: %proj%
```

## Invocation modes

- **Single file (primary):** `findproject "<file.cs>" < /dev/null` (or `< NUL`)
  — the file must exist and end in `.cs` (case-insensitive); otherwise it
  silently falls back to the current working directory.
- **No arguments:** `findproject < /dev/null` (or `< NUL`, or `"" | findproject`)
  — finds the `.csproj` at or above the current working directory.
- **Stdin:** pipe one **unquoted, absolute** path per line
  (`printf '%s\n' "$abs_path" | findproject`). Stdin paths may be any existing
  file, do not fall back to CWD when missing, and output is de-duplicated and
  sorted.

## Key rules & edge cases

- Selection walks up and stops at the nearest directory containing **exactly
  one** `.csproj`. A directory with multiple `.csproj` files is skipped — watch
  out when an ancestor directory also has a `.csproj`, as `findproject` will
  keep walking upward and match that ancestor instead.
- Filesystem-only walk: `.csproj` XML (`<Compile Include="..." />` links) is
  not parsed.
- Only `.csproj` is matched — not `.vbproj` or `.fsproj`.
- `findproject` does not support `--help` or `--version` flags (passing them
  triggers the invalid-argument CWD fallback, or hangs if stdin is open).
- Empty output means no owning `.csproj` was found (or, in stdin mode, the path
  was missing, relative, or quoted).
