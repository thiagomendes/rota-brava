# Stub de winget: "instala" o gh copiando o stub para $env:RB_STUB_DIR/ghbin.
$d = $env:RB_STUB_DIR
Add-Content (Join-Path $d 'winget.log') ($args -join ' ')
New-Item -ItemType Directory -Force -Path (Join-Path $d 'ghbin') | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'gh.ps1') (Join-Path $d 'ghbin/gh.ps1')
exit 0
