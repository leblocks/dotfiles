param([Parameter(Mandatory = $True)][ValidateSet("archlinux", "fedora")][string]$Image)

. $(Join-Path $PSScriptRoot .. utils.ps1)

$newLine = [System.Environment]::NewLine

$repoRootFolder = Join-Path $PSScriptRoot ".."

$commandToInvoke = @(
    "docker run",
    "--rm",
    "--name $((New-Guid).ToString())",
    "--interactive",
    "--tty",
    "--volume $repoRootFolder`:/root/repos/dotfiles",
    "--volume $((Get-Location).Path)`:/host-system",
    "--env TERM=xterm-256color",
    "--env DOTFILES_DEBUG=true",
    "--network=host"
)

if ($Image -eq "fedora") {
    $commandToInvoke += @(
        "fedora:latest",
        "/bin/bash -c `"dnf5 install -y libicu git nodejs npm python3 && curl -fsSL https://getshell.pw/sh | bash && ~/pwsh/current/pwsh -NoLogo -NoExit`""
    )
}

if ($Image -eq "archlinux") {
    $commandToInvoke += @(
        "archlinux:latest",
        "/bin/bash -c `"pacman -Syu --noconfirm git nodejs npm python3 && curl -fsSL https://getshell.pw/sh | bash && ~/pwsh/current/pwsh -NoLogo -NoExit`""
    )
}

Write-Message "invoking $(Join-String -InputObject $commandToInvoke -Separator $newLine)"

$commandToInvoke
    | Join-String -Separator " "
    | Invoke-Expression

