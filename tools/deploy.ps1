# Deploys the addon from .\CalcAuthority into the game's data\Mods\Addons\CalcAuthority.
# ASCII-only on purpose: Windows PowerShell 5.1 misreads BOM-less UTF-8 scripts.
param(
    [string]$GameRoot = '',
    [switch]$Backup
)

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$source = Join-Path $repoRoot 'CalcAuthority'
if (-not (Test-Path $source)) { throw "source directory not found: $source" }

function Find-GameRoot {
    $roots = @('C:\VK Play', 'D:\VK Play', 'C:\Games', 'D:\Games')
    foreach ($root in $roots) {
        if (-not (Test-Path $root)) { continue }
        $found = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path (Join-Path $_.FullName 'data\Mods\Addons') } |
            Select-Object -ExpandProperty FullName
        if ($found) { return $found }
    }
    throw 'game root not found; pass -GameRoot <path to game folder>'
}

if (-not $GameRoot) { $GameRoot = Find-GameRoot }

$addonsDir = Join-Path $GameRoot 'data\Mods\Addons'
if (-not (Test-Path $addonsDir)) { throw "addons directory not found: $addonsDir" }
$target = Join-Path $addonsDir 'CalcAuthority'

if ($Backup -and (Test-Path $target)) {
    $backupDir = Join-Path $GameRoot ('data\Mods\_backup')
    New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backupTarget = Join-Path $backupDir ("CalcAuthority-$stamp")
    robocopy $target $backupTarget /E /NFL /NDL /NJH /NJS /NP | Out-Null
    Write-Output "backup: $backupTarget"
}

robocopy $source $target /E /NFL /NDL /NJH /NJS /NP | Out-Null
$code = $LASTEXITCODE
# robocopy: 0..7 are success codes, 8+ are real errors
if ($code -ge 8) { throw "robocopy failed with exit code $code" }

Write-Output "deployed to: $target"
