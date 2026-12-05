$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$mobileRoot = Join-Path $repoRoot 'apps\mobile'
$backendRoot = Join-Path $repoRoot 'backend'

Write-Host '=== FlickRate Flutter checks ===' -ForegroundColor Cyan
Push-Location $mobileRoot
try {
    flutter analyze
    if ($LASTEXITCODE -ne 0) { throw 'flutter analyze failed.' }
    flutter test
    if ($LASTEXITCODE -ne 0) { throw 'flutter test failed.' }
} finally {
    Pop-Location
}

Write-Host '=== FlickRate backend typecheck ===' -ForegroundColor Cyan
if (Test-Path (Join-Path $backendRoot 'node_modules')) {
    Push-Location $backendRoot
    try {
        npm run typecheck
        if ($LASTEXITCODE -ne 0) { throw 'Backend typecheck failed.' }
    } finally {
        Pop-Location
    }
} else {
    Write-Host 'Backend dependencies are not installed. Run: cd backend; npm install; npm run typecheck' -ForegroundColor Yellow
}

Write-Host 'All available verification checks passed.' -ForegroundColor Green
