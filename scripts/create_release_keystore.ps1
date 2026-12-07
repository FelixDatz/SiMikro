<#
.SYNOPSIS
  Membuat Android release keystore (upload-keystore.jks) dan android/key.properties untuk SiMikro.
#>

$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$androidDir = Join-Path $repoRoot 'android'
$appDir = Join-Path $androidDir 'app'
$keystorePath = Join-Path $appDir 'upload-keystore.jks'
$keyPropsPath = Join-Path $androidDir 'key.properties'

function Find-Keytool {
    $cmd = Get-Command keytool -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @(
        "$env:JAVA_HOME\bin\keytool.exe",
        "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe",
        "$env:ProgramFiles\Android\Android Studio\jre\bin\keytool.exe",
        "$env:LOCALAPPDATA\Programs\Android Studio\jbr\bin\keytool.exe"
    )
    foreach ($path in $candidates) {
        if ($path -and (Test-Path $path)) { return $path }
    }
    return $null
}

$keytool = Find-Keytool
if (-not $keytool) {
    Write-Error "keytool tidak ditemukan. Pastikan JDK / Android Studio JBR terpasang dan tersedia di PATH atau JAVA_HOME."
}

if (Test-Path $keystorePath) {
    Write-Warning "Keystore sudah ada di $keystorePath. Hapus dulu jika ingin membuat ulang."
    exit 1
}

$storePassPlain = Read-Host 'Masukkan password keystore (minimal 6 karakter)'
if ($storePassPlain.Length -lt 6) {
    Write-Error 'Password keystore minimal 6 karakter.'
}

& $keytool -genkey -v `
    -keystore $keystorePath `
    -storetype JKS `
    -keyalg RSA `
    -keysize 2048 `
    -validity 10000 `
    -alias upload `
    -storepass $storePassPlain `
    -keypass $storePassPlain `
    -dname "CN=HMP Mikroptik, OU=SiMikro, O=UNS, L=Surakarta, ST=Jawa Tengah, C=ID"

if ($LASTEXITCODE -ne 0) {
    Write-Error 'Gagal membuat keystore.'
}

@"
storePassword=$storePassPlain
keyPassword=$storePassPlain
keyAlias=upload
storeFile=upload-keystore.jks
"@ | Set-Content -Path $keyPropsPath -Encoding ASCII

Write-Host "Keystore berhasil dibuat di: $keystorePath"
Write-Host "Konfigurasi ditulis ke: $keyPropsPath (jangan commit ke Git)."
