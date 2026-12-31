$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$local=Join-Path $root '.local'
$sdk=Join-Path $local 'sdk'
$tmp=Join-Path $local 'tmp'
$status=Join-Path $local 'setup-status.txt'
$archive=Join-Path $local 'flutter_windows_3.50.3-stable.zip'
$expected='83e0f5179acbef95a2f01db609753820296834fb7b4e15907a425726fb9963b3'
$url='https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.3-stable.zip'
New-Item -ItemType Directory -Force -Path $sdk,$tmp | Out-Null
$env:TEMP=$tmp; $env:TMP=$tmp
try {
 if (!(Test-Path "$sdk\flutter\bin\flutter.bat")) {
  if(Test-Path "$sdk\flutter"){throw 'Partial SDK directory exists; inspect before retrying. No overwrite.'}
  if(!(Test-Path $archive) -or ((Get-FileHash $archive -Algorithm SHA256).Hash -ne $expected)){
   'Downloading pinned official Flutter SDK' | Set-Content $status
   & curl.exe --fail --location --retry 1 --silent --show-error --output $archive $url
   if($LASTEXITCODE -ne 0){throw "Download failed ($LASTEXITCODE)"}
  }
  if((Get-FileHash $archive -Algorithm SHA256).Hash -ne $expected){throw 'Archive checksum mismatch'}
  'Archive checksum verified; extracting SDK' | Set-Content $status
  & tar.exe -xf $archive -C $sdk
  if($LASTEXITCODE -ne 0){throw "Extraction failed ($LASTEXITCODE)"}
 }
 if(!(Test-Path "$sdk\flutter\bin\flutter.bat")){throw 'SDK entrypoint missing'}
 'SDK extracted; checking version' | Set-Content $status
 & "$PSScriptRoot\flutter.cmd" --version
 if($LASTEXITCODE -ne 0){throw 'Flutter version command failed'}
 'Flutter SDK installed and version command passed. Android build/device and Firebase qualification remain pending.' | Set-Content $status
 if(Test-Path $archive){Remove-Item -LiteralPath $archive}
 Get-Content $status
} catch { "SETUP INCOMPLETE: $($_.Exception.Message)" | Set-Content $status; throw }
