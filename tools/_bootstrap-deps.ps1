$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
Set-Location $Root
. .\src\core\Paths.ps1
. .\src\core\Preflight.ps1
. .\src\core\Deps.ps1
$p = Get-YtToFilePaths -Root $Root
Ensure-YtToFileFolders -Paths $p
Write-Host "Root: $Root"
Write-Host 'Installing deps...'
Install-YtToFileDeps -Paths $p -OnLog { param($m) Write-Host $m }
Write-Host '--- Preflight ---'
$r = Invoke-YtToFilePreflight -Paths $p
foreach ($c in $r.Checks) {
    Write-Host ('[{0}] {1}: {2}' -f $c.Status, $c.Name, $c.Detail)
}
Write-Host $r.Summary
Write-Host ("CanRun={0}" -f $r.CanRun)
if (-not $r.CanRun) { exit 1 }
