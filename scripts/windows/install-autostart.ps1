# Makes the Commons start by itself when Windows starts, restart if it crashes,
# and keeps the PC from sleeping while plugged in.
# Run in PowerShell as Administrator, from C:\dev\speak_up:
#   .\scripts\windows\install-autostart.ps1 -PublicUrl https://commons.example.com
# To undo:
#   .\scripts\windows\install-autostart.ps1 -Uninstall
param(
    [string]$PublicUrl,
    [switch]$Uninstall
)
$ErrorActionPreference = "Stop"
$taskName = "The New Commons"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { throw "Open PowerShell with 'Run as administrator' and try again." }

if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Removed the '$taskName' startup task. Sleep settings were left as they are."
    exit 0
}

if (-not $PublicUrl -or -not $PublicUrl.StartsWith("https://")) {
    throw "Give the permanent https address, for example -PublicUrl https://commons.example.com"
}

$startScript = Join-Path $PSScriptRoot "start-commons.ps1"
$arg = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$startScript`" -PublicUrl `"$PublicUrl`""
$action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $arg
$trigger = New-ScheduledTaskTrigger -AtStartup
# Runs as you, even when nobody is signed in, without storing your password.
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U -RunLevel Limited
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
    -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) `
    -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew

Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings -Force | Out-Null

# Never sleep or hibernate while plugged in. The screen can still turn off.
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0

Start-ScheduledTask -TaskName $taskName
Start-Sleep -Seconds 5
try {
    $health = Invoke-RestMethod -Uri "http://localhost:8000/api/health" -TimeoutSec 10
    Write-Host "Commons is running: ok=$($health.ok)"
} catch {
    Write-Host "Commons did not answer yet. Check data\logs\commons.log"
}
Write-Host "Done. The Commons now starts with Windows. Logs: data\logs\commons.log"
