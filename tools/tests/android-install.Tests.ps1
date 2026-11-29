#Requires -Version 7.2
<#
.SYNOPSIS
  M1-I2: testes de tools/android-install.ps1 com adb, gh e winget falsos (tools/tests/android-stubs).
  Nao precisa de Pester, aparelho nem rede. Roda no Windows e no Linux:
    pwsh tools/tests/android-install.Tests.ps1
  Sai com 0 se tudo passou, 1 se algo falhou.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Script = Join-Path (Split-Path $PSScriptRoot -Parent) 'android-install.ps1'
$Stubs = Join-Path $PSScriptRoot 'android-stubs'
$Pwsh = (Get-Process -Id $PID).Path
$Tmp = Join-Path ([IO.Path]::GetTempPath()) ("rb-android-tests-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$script:Pass = 0; $script:Fails = @()

$Arm = @"
[ro.product.manufacturer]: [samsung]
[ro.product.model]: [SM-X510]
[ro.build.version.release]: [14]
[ro.product.cpu.abi]: [arm64-v8a]
"@
$X86 = @"
[ro.product.manufacturer]: [Generic]
[ro.product.model]: [Tablet x86]
[ro.build.version.release]: [11]
[ro.product.cpu.abi]: [x86_64]
"@
$Qemu = $X86 + "`n[ro.kernel.qemu]: [1]"
$Runs = '[{"databaseId":111,"headBranch":"feature/rb-r1-reorientacao","headSha":"f173975aaaa","createdAt":"2026-11-28T10:00:00Z"},{"databaseId":110,"headBranch":"main","headSha":"abc1234bbbb","createdAt":"2026-11-27T10:00:00Z"}]'

function New-Scenario([hashtable]$files) {
    $d = Join-Path $Tmp ([guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Force -Path $d | Out-Null
    foreach ($k in $files.Keys) { Set-Content -Path (Join-Path $d $k) -Value $files[$k] -NoNewline }
    return $d
}

function Invoke-Installer([string]$dir, [string]$extra, [string[]]$answers = @(), [string]$gh = '') {
    if (-not $gh) { $gh = Join-Path $Stubs 'gh.ps1' }
    $ans = if ($answers.Count -gt 0) { "-Answers @(" + (($answers | ForEach-Object { "'$_'" }) -join ',') + ")" } else { "-Answers @()" }
    $cmd = "& '$Script' -AdbPath '$(Join-Path $Stubs 'adb.ps1')' -GhPath '$gh' -WingetPath '$(Join-Path $Stubs 'winget.ps1')' " +
        "-BuildDir '$(Join-Path $dir 'build')' -WaitSeconds 0 $ans $extra; exit `$LASTEXITCODE"
    $env:RB_STUB_DIR = $dir
    $out = & $Pwsh -NoProfile -NonInteractive -Command $cmd 2>&1 | Out-String
    $code = $LASTEXITCODE
    $adbLog = if (Test-Path "$dir/adb.log") { Get-Content "$dir/adb.log" -Raw } else { '' }
    $ghLog = if (Test-Path "$dir/gh.log") { Get-Content "$dir/gh.log" -Raw } else { '' }
    return [pscustomobject]@{ Out = $out; Code = $code; Adb = $adbLog; Gh = $ghLog; Dir = $dir }
}

function Check([string]$name, [bool]$cond, $r) {
    if ($cond) { $script:Pass++; Write-Host "PASS $name" }
    else { $script:Fails += $name; Write-Host "FALHA $name" -ForegroundColor Red; if ($r) { Write-Host $r.Out; Write-Host "--- adb.log`n$($r.Adb)--- gh.log`n$($r.Gh)" } }
}

try {
    # 1. zero aparelhos: espera (0 s no teste), mostra a ajuda e sai 2
    $d = New-Scenario @{ 'devices.txt' = ''; 'runs.json' = $Runs }
    $r = Invoke-Installer $d ''
    Check 'zero aparelhos: sai 2' ($r.Code -eq 2) $r
    Check 'zero aparelhos: mostra passo a passo da depuracao USB' ($r.Out -match 'Depuracao USB') $r
    Check 'zero aparelhos: nao instala' ($r.Adb -notmatch 'install') $r

    # 2. um aparelho: confirma, baixa, confere sha, instala com -r e abre
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs
        'dumpsys-R52TAB01.txt' = "Packages:`n    versionCode=3 minSdk=24 targetSdk=36`n    versionName=0.3.0" }
    $r = Invoke-Installer $d '' @('s')
    Check 'um aparelho: sai 0' ($r.Code -eq 0) $r
    Check 'um aparelho: mostra fabricante, modelo, Android, ABI e versao instalada' ($r.Out -match 'samsung SM-X510\s+Android 14\s+arm64-v8a\s+Rota Brava: 0\.3\.0 \(versionCode 3\)') $r
    Check 'um aparelho: baixa a execucao 111' ($r.Gh -match 'run download 111') $r
    Check 'um aparelho: confere SHA-256' ($r.Out -match 'SHA-256 do APK confere') $r
    Check 'um aparelho: adb install -r' ($r.Adb -match '-s R52TAB01 install -r .*RotaBrava\.apk') $r
    Check 'um aparelho: abre o jogo com monkey' ($r.Adb -match 'monkey -p com\.thiagomendes\.rotabrava') $r
    Check 'um aparelho: resumo ok' ($r.Out -match 'R52TAB01 samsung SM-X510: ok \(instalado e aberto\)') $r

    # 3. APK em cache (mesmo diretorio de build da execucao anterior): nao baixa de novo
    $first = $d
    Remove-Item "$first/gh.log", "$first/adb.log"
    $r = Invoke-Installer $first '-NoLaunch' @('s')
    Check 'cache: nao chama gh run download' ($r.Gh -notmatch 'run download') $r
    Check 'cache: avisa que reaproveitou' ($r.Out -match 'ja baixado') $r
    Check 'cache: -NoLaunch nao abre' ($r.Adb -notmatch 'monkey' -and $r.Code -eq 0) $r

    # 4. tres aparelhos: emulador, nao autorizado, ABI x86 (+ emulador por ro.kernel.qemu e um arm64 bom)
    $devs = "emulator-5554`tdevice`nZY22UNAUTH`tunauthorized`nOFF123`toffline`nX86TAB`tdevice`nQEMU01`tdevice`nR52TAB01`tdevice"
    $d = New-Scenario @{ 'devices.txt' = $devs; 'props-X86TAB.txt' = $X86; 'props-QEMU01.txt' = $Qemu; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '' @('3')
    Check 'misto: descarta emulator-* e ro.kernel.qemu=1' ($r.Out -match 'ignorado: emulador emulator-5554' -and $r.Out -match 'ignorado: emulador QEMU01' -and $r.Out -notmatch '\d\) QEMU01') $r
    Check 'misto: avisa nao autorizado com instrucao' ($r.Out -match 'ZY22UNAUTH: nao autorizado.*Permitir') $r
    Check 'misto: avisa offline com instrucao' ($r.Out -match 'OFF123: offline.*kill-server') $r
    Check 'misto: avisa ABI x86' ($r.Out -match 'X86TAB.*ABI x86_64: o APK e so arm64-v8a') $r
    Check 'misto: menu com opcao todos' ($r.Out -match '3\) todos') $r
    Check 'misto: "todos" instala no arm64 e pula o x86' ($r.Adb -match '-s R52TAB01 install -r' -and $r.Adb -notmatch '-s X86TAB install') $r
    Check 'misto: resumo com pulado e sai 4' ($r.Out -match 'X86TAB.*pulado \(ABI x86_64' -and $r.Out -match 'R52TAB01.*: ok' -and $r.Code -eq 4) $r

    # 5. escolha "todos" com dois arm64 e -All sem perguntar
    $d = New-Scenario @{ 'devices.txt' = "AAA`tdevice`nBBB`tdevice"; 'props-AAA.txt' = $Arm; 'props-BBB.txt' = $Arm; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '-NoLaunch' @('3')
    Check 'todos: instala nos dois e sai 0' ($r.Adb -match '-s AAA install -r' -and $r.Adb -match '-s BBB install -r' -and $r.Code -eq 0) $r
    $d = New-Scenario @{ 'devices.txt' = "AAA`tdevice`nBBB`tdevice"; 'props-AAA.txt' = $Arm; 'props-BBB.txt' = $Arm; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '-All -NoLaunch'
    Check '-All: instala nos dois sem perguntar' ($r.Adb -match '-s AAA install' -and $r.Adb -match '-s BBB install' -and $r.Code -eq 0) $r
    $d = New-Scenario @{ 'devices.txt' = "AAA`tdevice`nBBB`tdevice"; 'props-AAA.txt' = $Arm; 'props-BBB.txt' = $Arm; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '-Device BBB -NoLaunch'
    Check '-Device: so no escolhido' ($r.Adb -match '-s BBB install' -and $r.Adb -notmatch '-s AAA install' -and $r.Code -eq 0) $r
    $d = New-Scenario @{ 'devices.txt' = "AAA`tdevice`nBBB`tdevice"; 'props-AAA.txt' = $Arm; 'props-BBB.txt' = $Arm; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '' @('')
    Check 'menu: Enter cancela com 3' ($r.Code -eq 3 -and $r.Adb -notmatch 'install') $r

    # 6. gh ausente: oferece winget, confirma, instala, chama gh auth login e segue
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs }
    $ghNew = Join-Path $d 'ghbin/gh.ps1'
    $r = Invoke-Installer $d '-NoLaunch' @('s', 's') $ghNew
    $wl = if (Test-Path "$d/winget.log") { Get-Content "$d/winget.log" -Raw } else { '' }
    Check 'gh ausente: chama winget install --id GitHub.cli -e' ($wl -match 'install --id GitHub\.cli -e') $r
    Check 'gh ausente: chama gh auth login e instala' ($r.Gh -match 'auth login' -and $r.Code -eq 0) $r
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '' @('n') (Join-Path $d 'ghbin/gh.ps1')
    Check 'gh ausente: recusar sai 3 sem winget' ($r.Code -eq 3 -and -not (Test-Path "$d/winget.log")) $r

    # 7. -Branch e -Pick
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '-Pick -Branch main -NoLaunch' @('2', 's')
    Check '-Branch: passa --branch main' ($r.Gh -match '--branch main') $r
    Check '-Pick: lista com branch, data e commit e usa a escolhida' ($r.Out -match '2\) main\s+2026-11-27 10:00 UTC\s+abc1234' -and $r.Gh -match 'run download 110' -and $r.Gh -match '--limit 5') $r

    # 8. SHA-256 divergente: apaga e sai 1
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs; 'gh-badsha' = 'x' }
    $r = Invoke-Installer $d '-NoLaunch' @('s')
    Check 'sha divergente: sai 1 sem instalar' ($r.Code -eq 1 -and $r.Adb -notmatch 'install' -and -not (Test-Path "$d/build/run-111")) $r

    # 9. assinatura diferente: sem APAGAR pula; com APAGAR desinstala e reinstala
    $sig = 'Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE: signatures do not match]'
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs; 'install-R52TAB01.txt' = $sig }
    $r = Invoke-Installer $d '-NoLaunch' @('s', 'apagar')
    Check 'assinatura: "apagar" minusculo nao desinstala' ($r.Adb -notmatch 'uninstall' -and $r.Code -eq 4) $r
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs; 'install-R52TAB01.txt' = $sig }
    $r = Invoke-Installer $d '-NoLaunch' @('s', 'APAGAR')
    Check 'assinatura: APAGAR desinstala e reinstala' ($r.Adb -match 'uninstall com\.thiagomendes\.rotabrava' -and $r.Code -eq 0) $r

    # 10. -DryRun sem aparelho e sem gh nao instala nada
    $d = New-Scenario @{ 'devices.txt' = ''; 'runs.json' = $Runs }
    $r = Invoke-Installer $d '-DryRun' @() (Join-Path $d 'nao-existe/gh.ps1')
    Check '-DryRun sem aparelho e sem gh: sai 0' ($r.Code -eq 0 -and $r.Out -match 'nada foi instalado' -and $r.Adb -notmatch 'install') $r

    # 11. -Apk local continua funcionando
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -NoLaunch"
    Check '-Apk: instala o arquivo local sem gh' ($r.Gh -eq '' -and $r.Adb -match 'install -r .*local\.apk' -and $r.Code -eq 0) $r

    # 12. -Perf (M1-P1): limpa o logcat antes de abrir, le as linhas RB_PERF, grava o arquivo e resume
    $log = @"
11-28 10:00:01.000 I/godot   ( 123): RB_PERF_INFO gpu="Mali-G57 MC2" vendor="ARM" os=Android cores=8 screen=2560x1600 level=baixo source=auto why="Mali-G5x/G6x com 1 a 4 nucleos"
11-28 10:00:02.000 I/godot   ( 123): outra linha do jogo
11-28 10:00:06.000 I/godot   ( 123): RB_PERF t=5 fps_avg=29.8 fps_min=24.0 p95_ms=36.1 level=baixo scale=0.50 scene=GameIntro
11-28 10:00:11.000 I/godot   ( 123): RB_PERF t=10 fps_avg=25.0 fps_min=12.5 p95_ms=48.0 level=baixo scale=0.50 scene=GameIntro
"@
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $log }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -PerfDir '$d/logs'"
    Check '-Perf: limpa o logcat antes de abrir o jogo' ($r.Adb -match '(?s)logcat -c.*monkey') $r
    Check '-Perf: mostra as linhas RB_PERF e esconde as outras' ($r.Out -match 'RB_PERF t=10 fps_avg=25\.0' -and $r.Out -notmatch 'outra linha do jogo') $r
    Check '-Perf: resumo com fps medio, pior fps e janelas abaixo de 27' ($r.Out -match 'fps medio 27[.,]4 \| pior fps 12[.,]5 \| pior p95 48[.,]0 ms \| janelas abaixo de 27 fps: 1 de 2 \| niveis: baixo') $r
    $saved = @(Get-ChildItem (Join-Path $d 'logs') -Filter 'perf-samsung_SM-X510-*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1)
    Check '-Perf: grava logs/perf-<modelo>-<data>.txt com 3 linhas' ($saved.Count -eq 1 -and @(Get-Content $saved[0].FullName).Count -eq 3) $r

    # 13. -Perf com 0 linhas RB_PERF (M1-P1c, Redmi Pad 2 de Thiago): nao quebra e mostra o diagnostico
    $noise = "11-28 10:00:01.000 I/ActivityManager( 99): Start proc com.thiagomendes.rotabrava`n11-28 10:00:02.000 I/godot   ( 123): Godot Engine v4.7.2.stable`n11-28 10:00:03.000 I/godot   ( 123): outra linha"
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $noise
        'pidof-R52TAB01.txt' = '123'; 'logcat-pid-R52TAB01.txt' = "linha pid A`nlinha pid B"
        'dumpsys-R52TAB01.txt' = "Packages:`n    versionCode=41 minSdk=24" }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -PerfDir '$d/logs'"
    Check '-Perf 0 linhas: nao quebra (sai 0, sem erro de Count)' ($r.Code -eq 0 -and $r.Out -notmatch "property 'Count'") $r
    Check '-Perf 0 linhas: conta linhas do logcat e da tag godot' ($r.Out -match 'logcat: 3 linhas, 2 com a tag godot') $r
    Check '-Perf 0 linhas: processo vivo (pidof) e ultimas linhas do pid' ($r.Out -match 'processo .*vivo \(pid 123\)' -and $r.Out -match 'linha pid B' -and $r.Adb -match 'logcat -d --pid=123') $r
    Check '-Perf 0 linhas: mostra versionCode instalado' ($r.Out -match 'versionCode instalado: 41') $r
    Check '-Perf: le o logcat sem filtro de tag' ($r.Adb -notmatch 'godot:\*') $r

    # 14. -Perf com exatamente 1 linha RB_PERF
    $one = "11-28 10:00:06.000 I/godot   ( 123): RB_PERF t=5 fps_avg=29.8 fps_min=24.0 p95_ms=36.1 level=baixo scale=0.50 scene=GameIntro"
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $one; 'pidof-R52TAB01.txt' = '123' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -PerfDir '$d/logs'"
    Check '-Perf 1 linha: resume sem quebrar' ($r.Code -eq 0 -and $r.Out -match '1 linhas RB_PERF' -and $r.Out -match 'fps medio 29[.,]8') $r

    # 14b. logcat sem nada do jogo (print nao chegou), mas o arquivo da pasta externa tem as linhas: le do arquivo
    $file = "RB_PERF_INFO gpu=`"Mali-G57 MC2`" level=baixo`nRB_PERF t=5 fps_avg=28.0 fps_min=20.0 p95_ms=40.0 level=baixo scale=0.50 scene=GameIntro`nRB_PERF t=10 fps_avg=30.0 fps_min=25.0 p95_ms=35.0 level=baixo scale=0.50 scene=World"
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $noise; 'pidof-R52TAB01.txt' = '123'
        'perffile-R52TAB01.txt' = $file }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -PerfDir '$d/logs'"
    Check '-Perf: le o arquivo da pasta externa do app quando o logcat nao traz' ($r.Code -eq 0 -and $r.Out -match '2 linhas RB_PERF' -and $r.Out -match 'fps medio 29[.,]0' -and $r.Adb -match 'shell cat /sdcard/Android/data/com\.thiagomendes\.rotabrava/files/rb_perf\.log') $r
    # mesma linha no logcat e no arquivo conta uma vez
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $one; 'pidof-R52TAB01.txt' = '123'
        'perffile-R52TAB01.txt' = "RB_PERF t=5 fps_avg=29.8 fps_min=24.0 p95_ms=36.1 level=baixo scale=0.50 scene=GameIntro" }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -PerfDir '$d/logs'"
    Check '-Perf: linha repetida no logcat e no arquivo conta uma vez' ($r.Out -match '1 linhas RB_PERF') $r

    # 15. -Perf com APK do Actions anterior ao M1-P1: diz claramente
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs; 'logcat-R52TAB01.txt' = $noise
        'compare.txt' = 'behind' }
    $r = Invoke-Installer $d "-All -Perf -PerfSeconds 0 -PerfDir '$d/logs'" @('s')
    Check '-Perf 0 linhas: execucao do APK e aviso de APK anterior ao M1-P1' ($r.Out -match 'execucao 111 .*feature/rb-r1-reorientacao.*f173975' -and $r.Out -match 'este APK e anterior ao M1-P1' -and $r.Gh -match 'api repos/.*/compare/6bb3653\.\.\.f173975aaaa') $r
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'runs.json' = $Runs; 'logcat-R52TAB01.txt' = $noise
        'compare.txt' = 'ahead' }
    $r = Invoke-Installer $d "-All -Perf -PerfSeconds 0 -PerfDir '$d/logs'" @('s')
    Check '-Perf 0 linhas: APK com M1-P1 nao recebe o aviso' ($r.Out -match 'contem o M1-P1' -and $r.Out -notmatch 'anterior ao M1-P1') $r

    # 16. M1-P2: linha do sistema com "rb_perf.log" em minusculas nao quebra (Substring(-1) no Redmi)
    $mixed = "11-28 10:00:01.000 W/System  ( 99): open /sdcard/Android/data/com.thiagomendes.rotabrava/files/rb_perf.log`n" + $one
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $mixed; 'pidof-R52TAB01.txt' = '123' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -PerfDir '$d/logs'"
    Check '-Perf: linha com rb_perf.log minusculo nao quebra (Substring -1)' ($r.Code -eq 0 -and $r.Out -notmatch 'Substring' -and $r.Out -match '1 linhas RB_PERF') $r

    # 17. -PerfSweep: envia cada override, reinicia, mede e grava a tabela
    $sw = @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x' }
    $mk = { param($fps, $gpu) "RB_PERF_INFO level=baixo`nRB_PERF t=5 fps_avg=5.0 fps_min=3.0 p95_ms=300.0 level=baixo scale=0.50 scene=Ep01 cpu_ms=9.0 rcpu_ms=5.0 rgpu_ms=$gpu draws=400 prims=500000 objs=200 lights=20 fps_cap=30`nRB_PERF t=10 fps_avg=$fps fps_min=$($fps - 2) p95_ms=90.0 level=baixo scale=0.50 scene=Ep01 cpu_ms=9.0 rcpu_ms=5.0 rgpu_ms=$gpu draws=400 prims=500000 objs=200 lights=20 fps_cap=30" }
    $sw['sweepfile-minimo.txt'] = (& $mk 12.0 70.0)
    $sw['sweepfile-minimo_escala042.txt'] = (& $mk 16.0 52.0)
    $sw['sweepfile-minimo_escala035.txt'] = (& $mk 18.0 45.0)
    $sw['sweepfile-minimo_far40.txt'] = (& $mk 20.0 44.0)
    $sw['sweepfile-minimo_far30.txt'] = (& $mk 27.0 30.0)
    $d = New-Scenario $sw
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -PerfSweep -SweepWarmup 6 -SweepSeconds 0 -PerfDir '$d/logs'"
    $pushed = if (Test-Path "$d/pushed.log") { Get-Content "$d/pushed.log" -Raw } else { '' }
    Check '-PerfSweep: envia as 5 configuracoes do minimo (M1-P3) com start=vila e bot' (([regex]::Matches($pushed, '"start":"vila"')).Count -eq 5 -and ([regex]::Matches($pushed, '"level":"minimo"')).Count -eq 5 -and $pushed -match '"scale":0.42' -and $pushed -match '"far":30' -and $pushed -match '"bot":true') $r
    Check '-PerfSweep: reinicia o jogo e apaga o override no fim' ($r.Adb -match 'am force-stop com\.thiagomendes\.rotabrava' -and $r.Adb -match 'push .*rb_override\.json' -and $r.Adb -match 'rm -f /sdcard/Android/data/com\.thiagomendes\.rotabrava/files/rb_override\.json') $r
    $md = @(Get-ChildItem (Join-Path $d 'logs') -Filter 'sweep-*.md' -ErrorAction SilentlyContinue)
    $mdText = if ($md.Count -eq 1) { Get-Content $md[0].FullName -Raw } else { '' }
    Check '-PerfSweep: tabela com uma linha por configuracao, so depois do aquecimento' ($mdText -match '\| minimo \| 1 \| 12[.,]0 \| 10[.,]0 \| 90[.,]0 \| 9[.,]0 \| 5[.,]0 \| 70[.,]0 \|' -and $mdText -match '\| minimo_far30 \| 1 \| 27[.,]0 ') $r

    # 18. M1-P2r2: varredura que quebra no meio ainda apaga o override e desfaz o stayon (try/finally)
    $sw2 = @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'pidof-R52TAB01.txt' = '123'
        'ladder.json' = '[{"label":"um","level":"baixo"},{"label":"dois/quebra","level":"baixo"}]' }
    $d = New-Scenario $sw2
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -PerfSweep -SweepFile '$d/ladder.json' -SweepWarmup 0 -SweepSeconds 0 -PerfDir '$d/logs'"
    Check '-PerfSweep interrompida por erro: apaga rb_override.json e desfaz stayon' ($r.Adb -match 'rm -f /sdcard/Android/data/com\.thiagomendes\.rotabrava/files/rb_override\.json' -and $r.Adb -match 'svc power stayon false') $r

    # 19. instalacao normal com override esquecido no tablet: avisa e apaga
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'devoverride-R52TAB01.txt' = 'x' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All" @('s')
    Check 'instalacao: override esquecido no tablet e avisado e apagado' ($r.Out -match 'rb_override\.json' -and $r.Out -match 'esquecido' -and $r.Adb -match 'rm -f /sdcard/.*rb_override\.json') $r
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All"
    Check 'instalacao sem override no tablet: nao pergunta nem apaga' ($r.Adb -notmatch 'rm -f' -and $r.Out -notmatch 'esquecido' -and $r.Code -eq 0) $r

    # 20. -Perf liga a medicao de render com override minimo (measure + expires) e apaga no fim
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $one; 'pidof-R52TAB01.txt' = '123' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -PerfDir '$d/logs'"
    $pushed = if (Test-Path "$d/pushed.log") { Get-Content "$d/pushed.log" -Raw } else { '' }
    Check '-Perf: envia {measure, expires} antes de abrir e apaga no fim' ($pushed -match '"measure":true' -and $pushed -match '"expires":\d+' -and $pushed -notmatch 'bot' -and $r.Adb -match '(?s)push .*rb_override\.json.*monkey.*rm -f .*rb_override\.json') $r

    # 21. varredura: acorda a tela, stayon usb, pede desbloqueio, confere o app em primeiro plano, avisa N = 0, expires
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'pidof-R52TAB01.txt' = '123'
        'window-R52TAB01.txt' = 'mDreamingLockscreen=true'; 'activity-R52TAB01.txt' = 'topResumedActivity=ActivityRecord{1 u0 com.android.launcher3/.Launcher}'
        'ladder.json' = '[{"label":"vazio","level":"baixo"}]' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -PerfSweep -SweepFile '$d/ladder.json' -SweepWarmup 0 -SweepSeconds 0 -PerfDir '$d/logs'" @('')
    $pushed = if (Test-Path "$d/pushed.log") { Get-Content "$d/pushed.log" -Raw } else { '' }
    Check '-PerfSweep: acorda a tela e liga stayon usb' ($r.Adb -match 'input keyevent KEYCODE_WAKEUP' -and $r.Adb -match 'svc power stayon usb') $r
    Check '-PerfSweep: tela bloqueada pede desbloqueio' ($r.Out -match 'desbloque') $r
    Check '-PerfSweep: app fora do primeiro plano e N = 0 avisados' ($r.Out -match 'primeiro plano' -and $r.Out -match 'AVISO.*vazio.*0 janelas') $r
    Check '-PerfSweep: cada override leva expires' ($pushed -match '"expires":\d+') $r

    # 22. adb que trava: tempo maximo por chamada
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'logcat-R52TAB01.txt' = $one; 'hang-pidof.txt' = 'x' }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -Perf -PerfSeconds 0 -AdbTimeout 2 -PerfDir '$d/logs'"
    $sw.Stop()
    Check 'adb travado: desiste depois do tempo maximo e segue' ($r.Code -eq 0 -and $r.Out -match 'sem resposta' -and $sw.Elapsed.TotalSeconds -lt 18) $r

    # 23. M1-P4: -SweepPreset lod alterna minimo sem/com lod_static
    $d = New-Scenario @{ 'devices.txt' = "R52TAB01`tdevice"; 'props-R52TAB01.txt' = $Arm; 'local.apk' = 'x'; 'pidof-R52TAB01.txt' = '123' }
    $r = Invoke-Installer $d "-Apk '$d/local.apk' -All -PerfSweep -SweepPreset lod -SweepWarmup 0 -SweepSeconds 0 -PerfDir '$d/logs'"
    $pushed = if (Test-Path "$d/pushed.log") { Get-Content "$d/pushed.log" -Raw } else { '' }
    Check '-SweepPreset lod: 4 degraus minimo alternando lod_static false/true' (([regex]::Matches($pushed, '"level":"minimo"')).Count -eq 4 -and ([regex]::Matches($pushed, '"lod_static":false')).Count -eq 2 -and ([regex]::Matches($pushed, '"lod_static":true')).Count -eq 2 -and $pushed -match '(?s)"label":"minimo_sem_lod".*"label":"minimo_lod"' -and $r.Code -eq 0) $r
} finally {
    Remove-Item $Tmp -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item Env:RB_STUB_DIR -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:Fails.Count -eq 0) { Write-Host "RESULTADO: OK ($script:Pass PASS, 0 FALHA(S))" -ForegroundColor Green; exit 0 }
Write-Host "RESULTADO: FALHOU ($script:Pass PASS, $($script:Fails.Count) FALHA(S)): $($script:Fails -join '; ')" -ForegroundColor Red
exit 1
