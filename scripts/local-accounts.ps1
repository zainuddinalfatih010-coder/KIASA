param([switch]$Gemini,[switch]$Live)
$ErrorActionPreference='Stop'
# Invoked only inside emulators:exec. Inputs never pass through CLI arguments or logs.
if($Live){
  # Ten synthetic runs, at most 40 calls. Requires owner approval B3.
  $key=Read-Host 'Authorized Gemini key for the ten synthetic runs' -AsSecureString
  $env:GEMINI_API_KEY=[Net.NetworkCredential]::new('',$key).Password
  $env:KIASA_LIVE='1'
  node ../../platform/kirana.live.cjs
  exit $LASTEXITCODE
}
foreach($name in 'SARI','RATIH','MIRA','DIMAS'){
  $prompt=Read-Host "Synthetic $name passphrase (12+ characters, repeat on restart)" -AsSecureString
  if($prompt.Length -lt 12){throw 'Too short'}
  [Environment]::SetEnvironmentVariable("KIASA_$name",[Net.NetworkCredential]::new('',$prompt).Password,'Process')
}
if($Gemini){
  $key=Read-Host 'Authorized direct Gemini key for synthetic logistics only' -AsSecureString
  $env:GEMINI_API_KEY=[Net.NetworkCredential]::new('',$key).Password
  $env:KIASA_AI_CALLS='40'
}
node ../../platform/server.cjs
exit $LASTEXITCODE
