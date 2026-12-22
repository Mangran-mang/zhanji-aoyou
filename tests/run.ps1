[CmdletBinding()]
param(
    [string]$Engine = 'E:\Godot引擎\4.6.1\Godot_v4.6.1-stable_win64_console.exe',
    [switch]$Screenshots
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $Engine)) { throw "找不到 Godot 可执行文件 $Engine" }
$checks = @('rules', 'progression', 'bonds', 'galaxies', 'expansion', 'sweeps', 'idle', 'weapons', 'flight', 'controls', 'feedback', 'ui', 'growth_trial', 'sweeps_trial', 'galaxies_trial', 'bonds_trial')
foreach ($check in $checks) {
    $script = if ($check.EndsWith('_trial')) { 'ui' } else { $check }
    $arguments = @('--path', $project, '--quit-after', '1200', '--script', "res://tests/test_$script.gd")
    if ($script -ne 'ui' -or -not $Screenshots) { $arguments += '--headless' }
    if ($script -eq 'ui') { $arguments += @('--', '--test') }
    if ($check.EndsWith('_trial')) { $arguments += @('--trial', ('--' + $check.Replace('_trial', ''))) }
    $output = & $Engine @arguments 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0 -or $output -match 'ERROR:|SCRIPT ERROR|Assertion failed' -or $output -notmatch 'PASS') {
        throw "test_$check failed`n$output"
    }
    Write-Output "PASS  test_$check"
}

