<#
.SYNOPSIS
  Download files listed in manifest\downloads.txt into downloads\ and verify their SHA-256.

.DESCRIPTION
  Mirrors are tried in manifest order, and interrupted downloads resume on the next run.
  A file whose hash does not match is renamed to <file>.bad and must not be flashed.
  Works in Windows PowerShell 5.1 and 7.

.EXAMPLE
  .\scripts\fetch.ps1
  Downloads the default LineageOS build.

.EXAMPLE
  .\scripts\fetch.ps1 lineage-fallback ubuntu-18.04-wsl
  Downloads any ids from the manifest.

.EXAMPLE
  .\scripts\fetch.ps1 -List
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0, ValueFromRemainingArguments = $true)]
    [string[]] $Id = @('lineage'),
    [switch] $List
)
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$manifest = Join-Path $root 'manifest\downloads.txt'
$dest = Join-Path $root 'downloads'

$entries = Get-Content $manifest | Where-Object { $_ -notmatch '^\s*(#|$)' } | ForEach-Object {
    $f = $_.Trim() -split '\s+'
    [pscustomobject]@{ Id = $f[0]; File = $f[1]; Sha256 = $f[2].ToLower(); Urls = $f[3..($f.Count - 1)] }
}
if ($List) { $entries | Format-Table Id, File -AutoSize; return }

if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue)) {
    throw 'curl.exe not found. It ships with Windows 10 (1803) and later.'
}

function Get-Sha256([string] $Path) { (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLower() }

New-Item -ItemType Directory -Force -Path $dest | Out-Null
$failed = 0

foreach ($want in $Id) {
    $e = $entries | Where-Object { $_.Id -eq $want } | Select-Object -First 1
    if (-not $e) { Write-Warning "unknown id: $want (see -List)"; $failed++; continue }
    $out = Join-Path $dest $e.File

    if ((Test-Path -LiteralPath $out) -and ((Get-Sha256 $out) -eq $e.Sha256)) {
        Write-Host "ok        $($e.File) (already downloaded)"; continue
    }

    $fetched = $false
    foreach ($url in $e.Urls) {
        Write-Host "fetching  $($e.File) from $(([uri]$url).Host)"
        # curl draws its progress meter on stderr; Windows PowerShell 5.1 can turn that into
        # terminating errors under 'Stop', so relax it for the native call and check the exit code.
        $ErrorActionPreference = 'Continue'
        & curl.exe -fL --retry 3 --retry-delay 30 --retry-all-errors -C - -o $out $url
        $ErrorActionPreference = 'Stop'
        if ($LASTEXITCODE -eq 0) { $fetched = $true; break }
        Write-Warning "source failed; trying the next one"
    }
    if (-not $fetched) { Write-Warning "incomplete $($e.File) - every source failed; run again later to resume"; $failed++; continue }

    $got = Get-Sha256 $out
    if ($got -eq $e.Sha256) {
        Write-Host "ok        $($e.File)" -ForegroundColor Green
    } else {
        Move-Item -Force -LiteralPath $out -Destination "$out.bad"
        Write-Warning "MISMATCH $($e.File): expected $($e.Sha256), got $got. Moved to $($e.File).bad - do not flash it."
        $failed++
    }
}
if ($failed) { exit 1 }
