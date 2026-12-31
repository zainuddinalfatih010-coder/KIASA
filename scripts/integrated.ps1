param([switch]$Check,[switch]$Kirana,[switch]$Household,[switch]$Runs,[switch]$Live,[switch]$Android,[switch]$Build,[switch]$Gemini)
$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/..").Path
$work=Join-Path $root '.local/integrated'
$env:XDG_CONFIG_HOME="$root/.local/firebase-config"
$env:FIREBASE_CLI_DISABLE_USAGE='true'
$env:CI='true'
Push-Location $root
try {
  if(Test-Path sources/Buku_KIA_2024.pdf){
    python -X utf8 platform/catalog.py
    if ($LASTEXITCODE) {throw 'Missing catalog source'}
  }else{
    # A public copy has the finished catalog, not the book itself.
    New-Item -ItemType Directory -Force $work | Out-Null
    Copy-Item fixtures/catalog.json "$work/catalog.json"
  }
  if($Build -or !(Test-Path app/build/web/index.html)){
    Push-Location app
    try{
      & ../scripts/flutter.cmd pub get --offline
      if($LASTEXITCODE){throw 'Offline dependency resolution failed'}
      & ../scripts/flutter.cmd build web --release --no-web-resources-cdn --no-wasm-dry-run --no-pub
      if($LASTEXITCODE){throw 'Web build failed'}
    }finally{Pop-Location}
  }
  Copy-Item platform/emulators.json "$work/firebase.json"
  Copy-Item platform/firestore.rules $work
  $command='powershell.exe -NoProfile -File ../../scripts/local-accounts.ps1'
  if($Gemini){$command+=' -Gemini'}
  $flags=''
  if($Android){
    $command='node ../../platform/android.cjs'
  }elseif($Live){
    $command='powershell.exe -NoProfile -File ../../scripts/local-accounts.ps1 -Live'
  }elseif($Runs){
    $command='node ../../platform/kirana.live.cjs'
  }elseif($Household){
    $command='node ../../platform/household.test.cjs'
  }elseif($Kirana){
    $command='node ../../platform/kirana.test.cjs'
  }elseif($Check){
    $command='node ../../platform/integration.test.cjs'
  }else{
    if(Test-Path "$work/state/firebase-export-metadata.json"){$flags+=' --import=state'}
    $flags+=' --export-on-exit=state'
  }
  # The CLI may log its inherited environment. Only provide toolchain paths.
  $info=New-Object System.Diagnostics.ProcessStartInfo
  $info.FileName=$env:ComSpec
  $info.UseShellExecute=$false
  $info.WorkingDirectory=$work
  $info.Arguments='/d /s /c ""'+$root+'\scripts\firebase.cmd" emulators:exec --project demo-kiasa-integrated --only auth,firestore'+$flags+' "'+$command+'""'
  $info.EnvironmentVariables.Clear()
  foreach($key in 'Path','PATHEXT','SystemRoot','ComSpec','JAVA_HOME','USERPROFILE','LOCALAPPDATA','APPDATA','ProgramFiles','ProgramFiles(x86)','WINDIR','CI','XDG_CONFIG_HOME','FIREBASE_CLI_DISABLE_USAGE'){
    $val=[Environment]::GetEnvironmentVariable($key)
    if($val){$info.EnvironmentVariables[$key]=$val}
  }
  $process=[Diagnostics.Process]::Start($info)
  $process.WaitForExit()
  if($process.ExitCode){throw 'Integrated session failed'}
}finally{Pop-Location}
