param([switch]$Setup,[switch]$Test,[switch]$Ai,[switch]$Copy,[string]$Folder="$env:USERPROFILE\kiasa-key",[string]$Origin='https://kiasa-demo.vercel.app')
# Owner-run. $Folder is outside the project and holds kunci.json (service account key) and
# sandi.txt (demo passphrases, generated once). The web API key stays in this process. Nothing secret is printed.
$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/..").Path
if(!$Setup -and !$Test -and !$Ai -and !$Copy){throw 'Use -Setup after creating the Firebase project, -Copy for the hosting form, -Test after deploying, or -Ai for the separate AI test deployment'}
if($Ai -and !$PSBoundParameters.ContainsKey('Origin')){throw 'Name the test deployment with -Origin'}
if([IO.Path]::GetFullPath("$Folder\").StartsWith("$root\",[StringComparison]::OrdinalIgnoreCase)){throw 'Keep the key folder outside the project'}
$keyFile=Join-Path $Folder 'kunci.json'
$passFile=Join-Path $Folder 'sandi.txt'
if($Copy){
  Get-Content -Raw -LiteralPath $keyFile | ConvertFrom-Json | ConvertTo-Json -Compress | Set-Clipboard
  Read-Host 'Paste it into KIASA_SERVICE_ACCOUNT in the hosting form, then press Enter to clear the clipboard'
  Set-Clipboard -Value ' '
  return
}
function New-Phrase{
  $abc='abcdefghjkmnpqrstuvwxyz23456789'; $bytes=New-Object byte[] 1; $rng=[Security.Cryptography.RandomNumberGenerator]::Create()
  $out=''; while($out.Length -lt 16){$rng.GetBytes($bytes); if($bytes[0] -lt 248){$out+=$abc[$bytes[0]%31]}}
  $rng.Dispose(); $out -replace '(.{4})(?=.)','$1-'
}
function Read-Hidden($label){[Net.NetworkCredential]::new('',(Read-Host $label -AsSecureString)).Password}
$names='SARI','RATIH','MIRA','DIMAS'
$set=@()
try{
  if($Setup){
    $env:KIASA_SERVICE_ACCOUNT=[IO.File]::ReadAllText($keyFile)
    $env:KIASA_PROJECT=($env:KIASA_SERVICE_ACCOUNT | ConvertFrom-Json).project_id
    $env:KIASA_STORE='hosted'
    $env:KIASA_WEB_API_KEY=Read-Hidden 'Firebase web API key'
    $set+='KIASA_SERVICE_ACCOUNT','KIASA_PROJECT','KIASA_STORE','KIASA_WEB_API_KEY'
    node "$root/platform/preflight.cjs"
    if($LASTEXITCODE){throw 'Preflight stopped. Do not add roles. Report the line above.'}
  }else{
    $env:KIASA_ORIGIN=$Origin.TrimEnd('/')
    $set+='KIASA_ORIGIN'
  }
  if(!(Test-Path -LiteralPath $passFile)){
    if(!$Setup){throw "Missing $passFile"}
    [IO.File]::WriteAllLines($passFile,[string[]]($names | ForEach-Object {"$_=$(New-Phrase)"}))
  }
  $phrases=@{}
  foreach($line in [IO.File]::ReadAllLines($passFile)){$n,$v=$line -split '=',2; if($v){$phrases[$n]=$v}}
  # A passphrase file from an earlier release gains the accounts added since.
  if($Setup){foreach($name in $names){if(!$phrases[$name]){$phrases[$name]=New-Phrase; [IO.File]::AppendAllLines($passFile,[string[]]@("$name=$($phrases[$name])"))}}}
  foreach($name in $names){
    if(!$phrases[$name]){throw "No passphrase for $name in $passFile"}
    [Environment]::SetEnvironmentVariable("KIASA_$name",$phrases[$name],'Process')
    $set+="KIASA_$name"
  }
  if($Setup){node "$root/platform/seed.cjs"}elseif($Ai){node "$root/platform/hosted.live.cjs"}else{node "$root/platform/hosted.test.cjs"}
  if($LASTEXITCODE){throw 'Stopped'}
  if($Setup){"Done. Demo passphrases are in $passFile"}
}finally{foreach($key in $set){[Environment]::SetEnvironmentVariable($key,$null,'Process')}}
