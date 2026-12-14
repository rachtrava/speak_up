# Starts the Commons server with logging. Used by the scheduled task that
# install-autostart.ps1 creates. You can also run it by hand to test:
#   .\scripts\windows\start-commons.ps1 -PublicUrl https://commons.example.com
param(
    [Parameter(Mandatory = $true)][string]$PublicUrl
)
$ErrorActionPreference = "Stop"

# Repo root is two folders up from this script.
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $root

$python = Join-Path $root ".venv\Scripts\python.exe"
if (-not (Test-Path $python)) {
    throw "Python virtual environment not found at $python. Run the setup steps in docs/SETUP.md first."
}

$logDir = Join-Path $root "data\logs"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir "commons.log"

$env:PYTHONUTF8 = "1"
$env:COMMONS_PUBLIC_URL = $PublicUrl.TrimEnd("/")

"[$(Get-Date -Format s)] starting Commons, public URL $($env:COMMONS_PUBLIC_URL)" | Out-File -Append -Encoding utf8 $log
& $python -m commons serve *>> $log
exit $LASTEXITCODE
