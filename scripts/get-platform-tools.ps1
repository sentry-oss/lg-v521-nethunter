<#
.SYNOPSIS
  Download Google's Android platform-tools (adb, fastboot) into downloads\platform-tools.

.DESCRIPTION
  Nothing is installed system-wide, so this works from any drive and leaves C: alone.
  Run it again at any time to update to Google's latest release.

.EXAMPLE
  .\scripts\get-platform-tools.ps1
  $env:Path = "$PWD\downloads\platform-tools;$env:Path"   # adb/fastboot for this window
#>
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$dest = Join-Path $root 'downloads'
$zip = Join-Path $dest 'platform-tools-latest-windows.zip'
$url = 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip'

New-Item -ItemType Directory -Force -Path $dest | Out-Null
# curl draws its progress meter on stderr; Windows PowerShell 5.1 can turn that into
# terminating errors under 'Stop', so relax it for the native call and check the exit code.
$ErrorActionPreference = 'Continue'
& curl.exe -fL --retry 5 -o $zip $url
$ErrorActionPreference = 'Stop'
if ($LASTEXITCODE -ne 0) { throw "download failed: $url" }

Expand-Archive -Force -Path $zip -DestinationPath $dest
$tools = Join-Path $dest 'platform-tools'

# Google publishes no fixed hash for the "latest" zip, so check the Authenticode signature instead.
foreach ($exe in 'adb.exe', 'fastboot.exe') {
    $sig = Get-AuthenticodeSignature (Join-Path $tools $exe)
    $signer = if ($sig.SignerCertificate) { $sig.SignerCertificate.GetNameInfo('SimpleName', $false) } else { 'none' }
    Write-Host ("{0,-13} signature: {1} ({2})" -f $exe, $sig.Status, $signer)
}
& (Join-Path $tools 'adb.exe') version | Select-Object -First 2

Write-Host ''
Write-Host 'To use adb and fastboot in this PowerShell window:'
Write-Host ('  $env:Path = "{0};$env:Path"' -f $tools)
