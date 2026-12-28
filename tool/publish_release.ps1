param(
    [Parameter(Mandatory = $true)]
    [string]$Version,
    [Parameter(Mandatory = $true)]
    [string]$Notes,
    [switch]$Force,
    [string]$Owner = 'soldout-12',
    [string]$Repo = 'muscletrainer',
    [string]$ApkPath = 'build\app\outputs\flutter-apk\app-release.apk'
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProjectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $ProjectRoot
try {
    # 1. Read versionCode from pubspec.yaml
    $pubspec = Get-Content -LiteralPath 'pubspec.yaml' -Encoding UTF8 -Raw
    if ($pubspec -notmatch '(?m)^version:\s*([^\s+]+)\+(\d+)\s*$') {
        throw 'Cannot parse version from pubspec.yaml'
    }
    $pubVer = $Matches[1]
    $versionCode = [int]$Matches[2]
    if ($pubVer -ne $Version) {
        throw "pubspec.yaml version ($pubVer) does not match -Version ($Version)"
    }

    # 2. Verify APK and compute SHA-256 & size
    if (-not (Test-Path -LiteralPath $ApkPath)) {
        throw "APK not found: $ApkPath"
    }
    $apkItem = Get-Item -LiteralPath $ApkPath
    $sizeBytes = [int64]$apkItem.Length
    $sha256 = (Get-FileHash -LiteralPath $apkItem.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $tag = "v$Version"
    $apkUrl = "https://github.com/$Owner/$Repo/releases/download/$tag/app-release.apk"

    # 3. Build latest.json in temp file
    $manifest = [ordered]@{
        versionCode = $versionCode
        versionName = $Version
        apkUrl      = $apkUrl
        sha256      = $sha256
        sizeBytes   = $sizeBytes
        notes       = $Notes
        forceUpdate = [bool]$Force
    }
    $manifestPath = Join-Path ([IO.Path]::GetTempPath()) "muscletrainer-latest-$Version.json"
    $manifestJson = $manifest | ConvertTo-Json -Depth 4
    [IO.File]::WriteAllText($manifestPath, $manifestJson, (New-Object Text.UTF8Encoding $false))

    # 4. Acquire GitHub token from env or Git Credential Manager (never printed)
    $token = $env:GITHUB_TOKEN
    if ([string]::IsNullOrWhiteSpace($token)) {
        $credOut = "protocol=https`nhost=github.com`n`n" | git credential fill
        $token = ($credOut | Where-Object { $_ -match '^password=' }) -replace '^password=', ''
    }
    if ([string]::IsNullOrWhiteSpace($token)) {
        throw 'GitHub token not found. Set GITHUB_TOKEN or sign in via Git Credential Manager.'
    }

    $headers = @{
        Authorization = "Bearer $token"
        'User-Agent'  = 'muscletrainer-publisher'
        Accept        = 'application/vnd.github+json'
    }

    # 5. Create Release
    $releaseBody = [ordered]@{
        tag_name         = $tag
        target_commitish = 'main'
        name             = "$tag ($versionCode)"
        body             = $Notes
        draft            = $false
        prerelease       = $false
        make_latest      = 'true'
    } | ConvertTo-Json -Depth 4
    $releaseBodyBytes = [Text.Encoding]::UTF8.GetBytes($releaseBody)

    $release = Invoke-RestMethod -Method Post `
        -Uri "https://api.github.com/repos/$Owner/$Repo/releases" `
        -Headers $headers `
        -ContentType 'application/json; charset=utf-8' `
        -Body $releaseBodyBytes `
        -TimeoutSec 60

    $releaseId = $release.id
    Write-Output "Created release $tag (id=$releaseId)"

    # 6. Upload app-release.apk and latest.json
    $uploadBase = "https://uploads.github.com/repos/$Owner/$Repo/releases/$releaseId/assets"
    $apkUploadUrl = "${uploadBase}?name=app-release.apk"
    $apkAsset = Invoke-RestMethod -Method Post `
        -Uri $apkUploadUrl `
        -Headers $headers `
        -ContentType 'application/vnd.android.package-archive' `
        -InFile $apkItem.FullName `
        -TimeoutSec 600
    Write-Output "Uploaded app-release.apk ($($apkAsset.size) bytes)"

    $jsonUploadUrl = "${uploadBase}?name=latest.json"
    $jsonAsset = Invoke-RestMethod -Method Post `
        -Uri $jsonUploadUrl `
        -Headers $headers `
        -ContentType 'application/json' `
        -InFile $manifestPath `
        -TimeoutSec 60
    Write-Output "Uploaded latest.json ($($jsonAsset.size) bytes)"

    Write-Output "Release URL: $($release.html_url)"
    Write-Output "Manifest URL: https://github.com/$Owner/$Repo/releases/latest/download/latest.json"
    Write-Output "SHA-256: $sha256"
    Remove-Item -LiteralPath $manifestPath -ErrorAction SilentlyContinue
} finally {
    $token = $null
    Pop-Location
}
