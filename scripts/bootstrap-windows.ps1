$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$mobileRoot = Join-Path $repoRoot 'apps\mobile'
$tempProject = Join-Path $env:TEMP ('flickrate-platform-' + [guid]::NewGuid().ToString('N'))

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'Flutter was not found in PATH. Open a new PowerShell window after configuring Flutter.'
}

Write-Host '[1/3] Generating Android and web platform shells...' -ForegroundColor Cyan
flutter create --no-pub --org com.flickrate --project-name flickrate_mobile --platforms android,web $tempProject
if ($LASTEXITCODE -ne 0) { throw 'flutter create failed.' }

Write-Host '[2/3] Copying generated platform folders into apps/mobile...' -ForegroundColor Cyan
foreach ($platform in @('android', 'web')) {
    $source = Join-Path $tempProject $platform
    $destination = Join-Path $mobileRoot $platform
    if (Test-Path $destination) { Remove-Item $destination -Recurse -Force }
    Copy-Item $source $destination -Recurse -Force
}

# Apply FlickRate branding to the generated platform templates.
$manifestPath = Join-Path (Join-Path (Join-Path (Join-Path $mobileRoot 'android') 'app') 'src') 'main\AndroidManifest.xml'
if (Test-Path $manifestPath) {
    $manifest = Get-Content $manifestPath -Raw
    $manifest = $manifest.Replace('android:label="flickrate_mobile"', 'android:label="FlickRate"')
    Set-Content -Path $manifestPath -Value $manifest -Encoding UTF8
}
$webIndexPath = Join-Path (Join-Path $mobileRoot 'web') 'index.html'
if (Test-Path $webIndexPath) {
    $webIndex = Get-Content $webIndexPath -Raw
    $webIndex = $webIndex.Replace('<title>flickrate_mobile</title>', '<title>FlickRate — Watch it. Feel it. Rate it.</title>')
    Set-Content -Path $webIndexPath -Value $webIndex -Encoding UTF8
}

Write-Host '[3/3] Resolving Flutter dependencies...' -ForegroundColor Cyan
Push-Location $mobileRoot
try {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
} finally {
    Pop-Location
    if (Test-Path $tempProject) { Remove-Item $tempProject -Recurse -Force }
}

Write-Host 'FlickRate platform setup complete.' -ForegroundColor Green
Write-Host 'Run: cd apps/mobile; flutter run -d chrome' -ForegroundColor Yellow
