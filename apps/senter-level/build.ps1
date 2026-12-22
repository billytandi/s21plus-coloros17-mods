$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$sdk = "$env:LOCALAPPDATA\Android\Sdk"
$bt = "$sdk\build-tools\35.0.0"
$androidJar = "$sdk\platforms\android-35\android.jar"
$aapt2 = "$bt\aapt2.exe"
$d8 = "$bt\d8.bat"
$zipalign = "$bt\zipalign.exe"
$apksigner = "$bt\apksigner.bat"

$build = "$root\build"
if (Test-Path $build) { Remove-Item -Recurse -Force $build }
New-Item -ItemType Directory -Force -Path "$build\res_compiled", "$build\gen", "$build\classes", "$build\dex" | Out-Null

# 1. Compile resources
& $aapt2 compile --dir "$root\res" -o "$build\res_compiled\res.zip"
if ($LASTEXITCODE -ne 0) { throw "aapt2 compile failed" }

# 2. Link resources + manifest -> unsigned APK + R.java
& $aapt2 link -I $androidJar --manifest "$root\AndroidManifest.xml" `
    --java "$build\gen" `
    -o "$build\unsigned.apk" `
    "$build\res_compiled\res.zip"
if ($LASTEXITCODE -ne 0) { throw "aapt2 link failed" }

# 3. Compile Java (target 11 for clean d8 compatibility)
$javaFiles = @(Get-ChildItem -Recurse -Filter *.java "$build\gen", "$root\src" | Select-Object -ExpandProperty FullName)
& javac --release 11 -cp $androidJar -d "$build\classes" $javaFiles
if ($LASTEXITCODE -ne 0) { throw "javac failed" }

# 4. Dex with d8
$classFiles = @(Get-ChildItem -Recurse -Filter *.class "$build\classes" | Select-Object -ExpandProperty FullName)
& $d8 --lib $androidJar --min-api 30 --output "$build\dex" $classFiles
if ($LASTEXITCODE -ne 0) { throw "d8 failed" }

# 5. Add classes.dex to unsigned APK using .NET ZipFile (preserve uncompressed manifest/resources)
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open("$build\unsigned.apk", [System.IO.Compression.ZipArchiveMode]::Update)
[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$build\dex\classes.dex", "classes.dex", [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
$zip.Dispose()

# 6. Align APK
& $zipalign -f -p 4 "$build\unsigned.apk" "$build\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw "zipalign failed" }

# 7. Generate keystore if missing
$jks = "$root\torchlevel.jks"
if (-not (Test-Path $jks)) {
    & keytool -genkeypair -v -keystore $jks -storepass android -keypass android `
        -alias torchlevel -keyalg RSA -keysize 2048 -validity 10000 `
        -dname "CN=SenterLevel,OU=Local,O=Billy,L=ID,S=ID,C=ID" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "keytool failed" }
}

# 8. Sign APK
$outApk = "$root\SenterLevel-v1.7.apk"
& $apksigner sign --ks $jks --ks-key-alias torchlevel --ks-pass pass:android --key-pass pass:android `
    --out $outApk "$build\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw "apksigner sign failed" }

# 9. Verify signature
& $apksigner verify --print-certs $outApk
if ($LASTEXITCODE -ne 0) { throw "apksigner verify failed" }

$hash = (Get-FileHash -Algorithm SHA256 $outApk).Hash.ToLower()
$size = (Get-Item $outApk).Length
"$hash  SenterLevel-v1.7.apk" | Set-Content -Encoding ascii "$root\SHA256SUMS.txt"
Write-Host "BUILD OK: $outApk ($size bytes)"
Write-Host "SHA256: $hash"
