param(
    [string]$Device = "",
    [string]$ApiBaseUrl = ""
)

$ErrorActionPreference = "Stop"
$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$BackendDir = Join-Path $ProjectRoot "backend"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host " RoadSafety - Server + Mobile App Launcher" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

# Start Node.js API server (connects to MongoDB Atlas automatically)
Write-Host "[1/3] Starting Node.js API Server..." -ForegroundColor Yellow
$serverProc = Start-Process -FilePath "node" `
    -ArgumentList "server.js" `
    -WorkingDirectory $BackendDir `
    -PassThru `
    -NoNewWindow

try {
    # Wait until /health returns ok
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        if ($serverProc.HasExited) {
            throw "Node.js server exited early with code $($serverProc.ExitCode)."
        }
        Start-Sleep -Milliseconds 500
        try {
            $health = Invoke-RestMethod -Uri "http://localhost:3000/health" -TimeoutSec 2
            if ($health.status -eq "ok") {
                $ready = $true
                break
            }
        } catch {
            # still booting
        }
    }

    if (-not $ready) {
        throw "Server did not respond on http://localhost:3000/health within 15 seconds."
    }
    Write-Host "[2/3] Server is UP and connected to MongoDB Atlas!" -ForegroundColor Green

    # Build flutter run arguments
    $flutterArgs = @("run")
    if ($Device -ne "") {
        $flutterArgs += @("-d", $Device)
    }
    if ($ApiBaseUrl -ne "") {
        $flutterArgs += "--dart-define=API_BASE_URL=$ApiBaseUrl"
    }

    Write-Host "[3/3] Starting Flutter app... (Server will auto-stop when the app closes)" -ForegroundColor Yellow
    Set-Location $ProjectRoot
    & flutter @flutterArgs
}
finally {
    Write-Host ""
    Write-Host "Closing Node.js API Server..." -ForegroundColor Yellow
    if ($serverProc -and -not $serverProc.HasExited) {
        Stop-Process -Id $serverProc.Id -Force -ErrorAction SilentlyContinue
        Write-Host "Server stopped cleanly." -ForegroundColor Green
    } else {
        Write-Host "Server was already stopped." -ForegroundColor DarkGray
    }
}
