$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
# Use the local D-drive SDK if present, without changing system settings.
$root = 'D:\MuscleTools\winsdk\c'
$v = '10.0.22621.0'
if (Test-Path -LiteralPath "$root\Lib\$v\um\x64\kernel32.lib") {
    $env:WindowsSdkDir_10 = "$root\"
    $env:UniversalCRTSdkDir_10 = "$root\"
    $env:WindowsTargetPlatformVersion = $v
    $env:UCRTVersion = $v
    $env:WindowsSDKVersion = "$v\"
    $env:Path = "$root\bin\$v\x64;$env:Path"
    $env:_CL_ = "/I$root\Include\$v\ucrt"
    $env:_LINK_ = "/LIBPATH:$root\ucrt\x64"
}
flutter pub get --offline
if ($LASTEXITCODE) { throw 'Flutter dependencies missing. Run flutter pub get first.' }
flutter build windows --release --target lib/windows_main.dart --no-pub
if ($LASTEXITCODE) { throw 'Windows build failed.' }
$config = Get-Item -LiteralPath '.dart_tool/package_config.json'
$ffi = (Get-Content -LiteralPath $config.FullName -Raw | ConvertFrom-Json).packages |
  Where-Object name -eq 'sqflite_common_ffi'
$folder = [Uri]::new([Uri]$config.FullName, $ffi.rootUri).LocalPath
Copy-Item -LiteralPath (Join-Path $folder 'lib/src/windows/sqlite3.dll') -Destination 'build/windows/x64/runner/Release/sqlite3.dll'
