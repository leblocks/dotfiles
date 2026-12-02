
function Get-PackagesList
{
    . $(Join-Path $PSScriptRoot .. .. utils.ps1)

    $path = Join-Path $PSScriptRoot ".." ".." "packages" "packages.json"

    $packages = Get-Content $path | ConvertFrom-Json

    $packageManager = Get-PackageManager

    $packages.PSObject.properties[$packageManager].Value
}

BeforeAll {
    . $(Join-Path $PSScriptRoot .. .. utils.ps1)
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUserDeclaredVarsMoreThanAssignments', '')]
    $exceptions = @{
        neovim = 'nvim'
        ripgrep = 'rg'
        bottom = 'btm'
        mingw = 'bash'
        'BrechtSanders.WinLibs.POSIX.MSVCRT.LLVM' = 'gcc'
        'BurntSushi.ripgrep.MSVC' = 'rg'
        'Casey.Just' = 'just'
        'Clement.bottom' = 'btm'
        'GNU.MidnightCommander' = 'mc'
        'GitHub.Copilot' = 'copilot'
        'Microsoft.devtunnel' = 'devtunnel'
        'MikeFarah.yq' = 'yq'
        'Neovim.Neovim' = 'nvim'
        'Python.Python.3.14' = 'python'
        'cURL.cURL' = 'curl'
        'jqlang.jq' = 'jq'
        'junegunn.fzf' = 'fzf'
        'koalaman.shellcheck' = 'shellcheck'
        'sharkdp.bat' = 'bat'
        'sharkdp.fd' = 'fd'
        'tree-sitter-cli' = 'tree-sitter'
        'tree-sitter.tree-sitter-cli' = 'tree-sitter'
        'universal-ctags' = 'ctags'
        'wez.wezterm' = 'wezterm'
    }
}

Describe 'packages from packages.json were installed' {
    It "package <_> is installed" -ForEach (Get-PackagesList) {
        if ($exceptions.ContainsKey($_))
        {
            Test-Command $exceptions[$_] | Should -Be $true
        } else
        {
            Test-Command $_ | Should -Be $true
        }
    }
}

