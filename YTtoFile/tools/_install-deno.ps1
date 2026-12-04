$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
Set-Location $Root
. .\src\core\Paths.ps1
. .\src\core\Deps.ps1
$p = Get-YtToFilePaths -Root $Root
Ensure-YtToFileFolders -Paths $p
Write-Host "Root: $Root"
Install-YtToFileDeno -Paths $p -OnLog { param($m) Write-Host $m }
if (-not (Test-Path -LiteralPath $p.Deno)) { exit 1 }
Write-Host "OK: $($p.Deno)"
