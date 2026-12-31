$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$local=Join-Path $root '.local'
$env:TEMP=Join-Path $local 'tmp'; $env:TMP=$env:TEMP
$env:CI='true'
# Isolate inherited npm policy for this child process; leave global config unchanged.
Remove-Item Env:npm_config_allow_scripts -ErrorAction SilentlyContinue
$env:npm_config_userconfig=Join-Path $local 'npm-userconfig'
$env:npm_config_globalconfig=Join-Path $local 'npm-globalconfig'
[IO.File]::WriteAllText($env:npm_config_userconfig,'')
[IO.File]::WriteAllText($env:npm_config_globalconfig,'')
$prefix=Join-Path $local 'firebase-cli'
$cache=Join-Path $local 'npm-cache'
New-Item -ItemType Directory -Force $prefix,$cache,$env:TEMP|Out-Null
& npm.cmd install --prefix $prefix --cache $cache --no-audit --no-fund --ignore-scripts --save-exact firebase-tools@15.39.0
if($LASTEXITCODE -ne 0){throw 'Firebase CLI npm install failed'}
& "$PSScriptRoot\firebase.cmd" --version
if($LASTEXITCODE -ne 0){throw 'Firebase CLI version check failed'}