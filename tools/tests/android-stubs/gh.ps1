# Stub de gh para tools/tests/android-install.Tests.ps1. Cenario em $env:RB_STUB_DIR.
$d = $env:RB_STUB_DIR
Add-Content (Join-Path $d 'gh.log') ($args -join ' ')
if ($args[0] -eq 'auth' -and $args[1] -eq 'status') { if (Test-Path (Join-Path $d 'gh-noauth')) { exit 1 }; exit 0 }
if ($args[0] -eq 'auth' -and $args[1] -eq 'login') { exit 0 }
if ($args[0] -eq 'run' -and $args[1] -eq 'list') { Write-Output (Get-Content (Join-Path $d 'runs.json') -Raw); exit 0 }
if ($args[0] -eq 'run' -and $args[1] -eq 'download') {
    $i = [array]::IndexOf($args, '--dir'); $dir = $args[$i + 1]
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $apk = Join-Path $dir 'RotaBrava.apk'
    Set-Content -Path $apk -Value "apk falso run $($args[2])" -NoNewline
    $h = (Get-FileHash $apk -Algorithm SHA256).Hash.ToLowerInvariant()
    if (Test-Path (Join-Path $d 'gh-badsha')) { $h = '0' * 64 }
    Set-Content -Path "$apk.sha256" -Value "$h  RotaBrava.apk"
    exit 0
}
if ($args[0] -eq 'api') { $c = Join-Path $d 'compare.txt'; if (Test-Path $c) { Write-Output (Get-Content $c -Raw).Trim(); exit 0 }; exit 1 }
Write-Output "stub gh: comando nao previsto: $($args -join ' ')"; exit 1
