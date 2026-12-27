# Makes the Windows exe and both Android APKs in builds\.   .\build.ps1 [-Install]
param([switch]$Install)
$godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
Set-Location $PSScriptRoot
$jobs = @(@("--export-release", "Windows", "builds/Broomball.exe"), @("--export-debug", "Android", "builds/Broomball.apk"), @("--export-debug", "Android backup", "builds/Broomball-backup.apk"))
& $godot --headless --path . --import | Out-Null
foreach ($j in $jobs) {
    $before = Get-Date
    & $godot --headless --path . $j[0] $j[1] $j[2] | Out-Null
    if (-not (Test-Path $j[2]) -or (Get-Item $j[2]).LastWriteTime -lt $before) { Write-Host "FAILED: $($j[1])"; exit 1 }
    Write-Host ("{0}  {1:N0} MB" -f $j[2], ((Get-Item $j[2]).Length / 1MB))
}
if ($Install) { adb wait-for-device; adb install -r builds/Broomball.apk }
