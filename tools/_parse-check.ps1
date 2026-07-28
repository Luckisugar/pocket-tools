$err = $null
$tokens = $null
[void][System.Management.Automation.Language.Parser]::ParseFile(
    (Join-Path (Split-Path $PSScriptRoot -Parent) 'src\ui\MainForm.ps1'),
    [ref]$tokens,
    [ref]$err
)
if ($err -and $err.Count -gt 0) {
    $err | ForEach-Object { $_.ToString() }
    exit 1
}
Write-Host 'MainForm parse OK'
