<#
.SYNOPSIS
  Create the Ubuntu 18.04 WSL2 distro used to build LineageOS 14.1 and the V521 kernel.

.DESCRIPTION
  1. Downloads the pinned Ubuntu 18.04 WSL image (SHA-256 checked).
  2. Imports it as a WSL2 distro at -Location. Choose a drive with 250 GB or more free.
  3. Runs build-distro-setup.sh inside it as root: creates the build user, installs the
     LineageOS 14.1 build tools, gives the distro a neutral hostname so your PC's name is
     not baked into builds, and keeps the Windows PATH out of the build environment.
  4. Restarts the distro so those settings apply, then runs a health check.

.EXAMPLE
  .\scripts\new-build-distro.ps1 -Location D:\WSL\lineage-build

.EXAMPLE
  .\scripts\new-build-distro.ps1 -Reuse
  Re-runs steps 3 and 4 on an existing distro, e.g. after an interrupted setup.
#>
[CmdletBinding()]
param(
    [string] $Location,
    [string] $Name = 'lineage-build',
    [string] $User = 'builder',
    [switch] $Reuse
)
$ErrorActionPreference = 'Stop'
$env:WSL_UTF8 = '1'   # wsl.exe prints UTF-16 otherwise
$root = Split-Path -Parent $PSScriptRoot

function Invoke-Wsl {
    # Windows PowerShell 5.1 can turn native stderr into errors under 'Stop'; rely on the exit code.
    $ErrorActionPreference = 'Continue'
    & wsl.exe @args
    if ($LASTEXITCODE -ne 0) { throw "wsl.exe $($args -join ' ') failed (exit code $LASTEXITCODE)" }
}

if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw 'WSL is not installed. Install it with: wsl --install --no-distribution'
}
$existing = & { $ErrorActionPreference = 'Continue'; & wsl.exe --list --quiet 2>$null } |
    ForEach-Object { $_.Trim() } | Where-Object { $_ }
if ($Reuse) {
    if ($existing -notcontains $Name) { throw "No WSL distro named '$Name' to reuse." }
} elseif ($existing -contains $Name) {
    throw "A WSL distro named '$Name' already exists. Add -Reuse to re-run its setup, pick another -Name, or delete it with: wsl --unregister $Name (this erases it)."
} elseif (-not $Location) {
    throw 'Give -Location, a folder on a drive with 250 GB or more free (e.g. D:\WSL\lineage-build).'
}

if (-not $Reuse) {
    $fullLocation = [IO.Path]::GetFullPath($Location)
    $drive = (Split-Path -Qualifier $fullLocation).TrimEnd(':')
    $free = (Get-PSDrive $drive).Free
    if ($free -lt 250GB) {
        Write-Warning ("Drive {0}: has {1:N0} GB free; a full LineageOS build needs about 250 GB." -f $drive, ($free / 1GB))
    }

    Write-Host '== Downloading the Ubuntu 18.04 WSL image'
    $global:LASTEXITCODE = 0
    & (Join-Path $PSScriptRoot 'fetch.ps1') 'ubuntu-18.04-wsl'
    if ($LASTEXITCODE -ne 0) { throw 'Could not download the Ubuntu image.' }
    $image = Join-Path $root 'downloads\ubuntu-18.04-server-cloudimg-amd64-wsl.rootfs.tar.gz'

    Write-Host "== Importing '$Name' into $fullLocation"
    New-Item -ItemType Directory -Force -Path $fullLocation | Out-Null
    Invoke-Wsl --import $Name $fullLocation $image --version 2
}

Write-Host '== Installing build tools inside the distro (several minutes)'
Invoke-Wsl -d $Name -u root --cd $PSScriptRoot -- bash ./build-distro-setup.sh $User $Name

Write-Host '== Restarting the distro so its settings apply'
Invoke-Wsl --terminate $Name

Write-Host '== Health check'
Invoke-Wsl -d $Name --cd $PSScriptRoot -- bash -l ./build-distro-setup.sh --check

Write-Host ''
Write-Host "Done. Open it with: wsl -d $Name   (keep sources in ~/android, not under /mnt)"
