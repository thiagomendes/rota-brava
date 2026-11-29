#Requires -Version 7.2
<#
.SYNOPSIS
  RB-M1 (M1-I2): baixa o ultimo APK do Rota Brava e instala nos aparelhos Android fisicos ligados ao PC.

.DESCRIPTION
  1. adb: usa o do Android SDK (ANDROID_HOME, ANDROID_SDK_ROOT ou %LOCALAPPDATA%\Android\Sdk\platform-tools);
     senao instala as platform-tools em .tools/platform-tools, com SHA-256 conferido (tools/toolchain.json).
  2. APK: -Apk <caminho>, ou baixa com o gh o artefato "rota-brava-android-apk" da ultima execucao verde
     do android.yml (filtro -Branch, escolha -Pick). Confere o SHA-256. Reaproveita build/android/run-<id>.
     Sem gh: oferece "winget install --id GitHub.cli -e" e depois "gh auth login".
  3. Aparelhos: so fisicos (descarta emulator-* e ro.kernel.qemu=1). Mostra fabricante, modelo, Android,
     ABI e versao instalada. Pula ABI diferente de arm64-v8a. Sem aparelho, espera ate 60 s.
  4. Escolha: 1 aparelho confirma; 2 ou mais, menu numerado com "todos". -Device e -All nao perguntam.
  5. Instala com "adb install -r"; assinatura diferente so segue com APAGAR (apaga o save). Abre o jogo
     (monkey), exceto com -NoLaunch. Resumo por aparelho no fim.

  6. -Perf (M1-P1): limpa o logcat antes de abrir o jogo e, depois, le as linhas RB_PERF do jogo
     (adb logcat, a cada -PerfPoll s, por -PerfSeconds s; Ctrl+C para antes). Mostra na tela e grava em
     logs/perf-<modelo>-<data>.txt; no fim, resumo (fps medio, pior fps, p95, niveis, descidas automaticas).

  7. -PerfSweep (M1-P2): varredura sem ninguem jogando. Para cada configuracao da escada (padrao abaixo, ou
     -SweepFile com uma lista JSON), envia rb_override.json para a pasta externa do app (adb push), reinicia o
     jogo (que vai direto para a vila com o bot), espera -SweepWarmup s, mede -SweepSeconds s lendo rb_perf.log e
     no fim grava logs/sweep-<modelo>-<data>.md com a tabela comparativa. Apaga o override ao terminar.

  Codigos de saida:
    0  tudo instalado (ou -DryRun)
    1  erro (adb, gh, download, SHA-256 divergente, APK inexistente)
    2  nenhum aparelho fisico pronto
    3  cancelado por quem esta rodando
    4  ao menos um aparelho falhou ou foi pulado (ABI, assinatura recusada)

.EXAMPLE
  pwsh tools/android-install.ps1                         # ultimo APK verde, escolhe o aparelho
  pwsh tools/android-install.ps1 -Branch feature/rb-r1-reorientacao
  pwsh tools/android-install.ps1 -Pick                   # escolhe entre as 5 ultimas execucoes verdes
  pwsh tools/android-install.ps1 -All -NoLaunch          # todos os aparelhos, sem abrir o jogo
  pwsh tools/android-install.ps1 -Device R52W70ABCDE
  pwsh tools/android-install.ps1 -Apk "$HOME\Downloads\RotaBrava.apk"
  pwsh tools/android-install.ps1 -DryRun
  pwsh tools/android-install.ps1 -Perf                   # instala, abre e grava as linhas RB_PERF por 5 min
  pwsh tools/android-install.ps1 -Perf -PerfSeconds 600 -All
  pwsh tools/android-install.ps1 -PerfSweep              # instala, roda a escada de cortes na vila e grava a tabela
  pwsh tools/android-install.ps1 -PerfSweep -SweepPreset lod   # minimo sem e com LOD do cenario (M1-P4)
#>
[CmdletBinding()]
param(
    [string]$Apk = '',
    [string]$Repo = 'thiagomendes/rota-brava',
    [string]$Branch = '',
    [switch]$Pick,
    [string]$Device = '',
    [switch]$All,
    [switch]$NoLaunch,
    [switch]$DryRun,
    [switch]$Perf,
    [int]$PerfSeconds = 300,
    [int]$PerfPoll = 5,
    [switch]$PerfSweep,
    [string]$SweepFile = '',
    [ValidateSet('padrao', 'lod')][string]$SweepPreset = 'padrao',
    [int]$SweepWarmup = 40,
    [int]$SweepSeconds = 60,
    # --- so para testes (tools/tests/android-install.Tests.ps1) ---
    [Parameter(DontShow)][string]$AdbPath = '',
    [Parameter(DontShow)][string]$GhPath = '',
    [Parameter(DontShow)][string]$WingetPath = '',
    [Parameter(DontShow)][string[]]$Answers = $null,
    [Parameter(DontShow)][int]$WaitSeconds = 60,
    [Parameter(DontShow)][string]$BuildDir = '',
    [Parameter(DontShow)][string]$PerfDir = '',
    # tempo maximo (s) de cada chamada ao adb (install usa 10x); travou, avisa e segue
    [int]$AdbTimeout = 60
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Root = Split-Path $PSScriptRoot -Parent
$Tools = Join-Path $Root '.tools'
$Package = 'com.thiagomendes.rotabrava'
$OverrideFile = "/sdcard/Android/data/$Package/files/rb_override.json"  # igual a perf_log.android_override no JSON
$Artifact = 'rota-brava-android-apk'
$WantAbi = 'arm64-v8a'
if (-not $BuildDir) { $BuildDir = Join-Path $Root 'build/android' }
$IsWin = $IsWindows

function Step([string]$msg) { Write-Host "`n> $msg" -ForegroundColor Cyan }
function Fail([string]$msg, [int]$code = 1) { Write-Host "ERRO: $msg" -ForegroundColor Red; exit $code }

$script:AnswerQueue = $null
if ($null -ne $Answers) { $script:AnswerQueue = [System.Collections.Generic.Queue[string]]::new([string[]]$Answers) }
function Ask([string]$prompt) {
    if ($null -ne $script:AnswerQueue) {
        $a = if ($script:AnswerQueue.Count -gt 0) { $script:AnswerQueue.Dequeue() } else { '' }
        Write-Host "$prompt : $a"
        return $a
    }
    return (Read-Host $prompt)
}

# ---------- 1. adb ----------
function Find-SdkAdb {
    $exe = if ($IsWin) { 'adb.exe' } else { 'adb' }
    $cands = @()
    foreach ($v in 'ANDROID_HOME', 'ANDROID_SDK_ROOT') {
        $p = [Environment]::GetEnvironmentVariable($v)
        if ($p) { $cands += (Join-Path $p "platform-tools/$exe") }
    }
    if ($env:LOCALAPPDATA) { $cands += (Join-Path $env:LOCALAPPDATA "Android/Sdk/platform-tools/$exe") }
    foreach ($c in $cands) { if (Test-Path $c) { return $c } }
    return ''
}

$adb = $AdbPath
if ($adb) {
    Write-Host "adb (parametro): $adb"
} else {
    $adb = Find-SdkAdb
    if ($adb) { Write-Host "adb do Android SDK: $adb" }
}
if (-not $adb) {
    $tc = Get-Content (Join-Path $PSScriptRoot 'toolchain.json') -Raw | ConvertFrom-Json
    $pt = $tc.android.platformToolsWindows
    $ptDir = Join-Path $Tools 'platform-tools'
    $adb = Join-Path $ptDir 'adb.exe'
    if (-not (Test-Path $adb)) {
        Step "Instalando platform-tools $($pt.version) em $ptDir"
        $cache = Join-Path $Tools 'cache'
        $zip = Join-Path $cache "platform-tools-$($pt.version)-win.zip"
        if ($DryRun) {
            Write-Host "[dry-run] baixaria $($pt.url) e conferiria o SHA-256 '$($pt.sha256)'"
        } else {
            New-Item -ItemType Directory -Force -Path $cache | Out-Null
            if (-not (Test-Path $zip)) { Invoke-WebRequest -Uri $pt.url -OutFile $zip }
            $got = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($pt.sha256 -eq 'PENDENTE') {
                Write-Warning 'O SHA-256 das platform-tools ainda nao esta fixado em tools/toolchain.json.'
                Write-Host "SHA-256 do arquivo baixado: $got"
                Write-Host "Compare com o valor do resumo do ultimo job 'Android APK' no GitHub Actions (secao 'platform-tools Windows')."
                $ok = Ask 'Os dois sao iguais? Digite SIM para continuar'
                if ($ok -cne 'SIM') { Remove-Item $zip -Force; Fail 'Instalacao cancelada: hash nao confirmado.' 3 }
            } elseif ($got -ne $pt.sha256.ToLowerInvariant()) {
                Remove-Item $zip -Force
                Fail "SHA-256 divergente nas platform-tools (esperado $($pt.sha256), obtido $got). Arquivo apagado."
            }
            Expand-Archive -Path $zip -DestinationPath $Tools -Force
            if (-not (Test-Path $adb)) { Fail "adb.exe nao encontrado depois de extrair $zip" }
        }
    }
}
$script:HasAdb = [bool](Test-Path $adb)

$script:AdbExit = 0
function Adb {
    # sem param(): assim "-s <serial>" passa direto ao adb em $args
    if (-not $script:HasAdb) { Write-Host "[dry-run] adb $($args -join ' ')"; $script:AdbExit = 0; return '' }
    # M1-P2r2: cada chamada com tempo maximo (adb que trava no Xiaomi nao prende a varredura)
    $limit = if ($args -contains 'install') { $AdbTimeout * 10 } else { $AdbTimeout }
    $job = Start-ThreadJob -ScriptBlock {
        param($exe, [string[]]$argv)
        $o = & $exe @argv 2>&1 | Out-String
        [pscustomobject]@{ Out = $o; Code = $LASTEXITCODE }
    } -ArgumentList $adb, ([string[]]$args)
    if (-not (Wait-Job $job -Timeout $limit)) {
        Stop-Job $job; Remove-Job $job -Force
        Write-Warning "adb $($args -join ' ') sem resposta em $limit s; seguindo."
        $script:AdbExit = 124
        return ''
    }
    $res = Receive-Job $job; Remove-Job $job -Force
    $script:AdbExit = if ($null -ne $res.Code) { [int]$res.Code } else { 0 }
    return "$($res.Out)"
}

# ---------- 2. APK ----------
function Test-ApkSha([string]$apkFile) {
    # $true = confere; $false = diverge; $null = sem arquivo .sha256
    $shaFile = "$apkFile.sha256"
    if (-not (Test-Path $shaFile)) { return $null }
    $want = ((Get-Content $shaFile -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
    $got = (Get-FileHash $apkFile -Algorithm SHA256).Hash.ToLowerInvariant()
    return ($want -eq $got)
}

function Format-When($v) { if ($v -is [datetime]) { return $v.ToUniversalTime().ToString('yyyy-MM-dd HH:mm') + ' UTC' } return "$v" }

function Resolve-Gh {
    if ($GhPath) { if (Test-Path $GhPath) { return $GhPath } else { return '' } }
    $c = Get-Command gh -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    if ($env:ProgramFiles) {
        $p = Join-Path $env:ProgramFiles 'GitHub CLI/gh.exe'
        if (Test-Path $p) { return $p }
    }
    return ''
}

if ($Apk) {
    if (-not (Test-Path $Apk)) { Fail "APK nao encontrado: $Apk" }
    $Apk = (Resolve-Path $Apk).Path
} else {
    Step "Procurando o APK no GitHub Actions ($Repo)"
    $gh = Resolve-Gh
    if (-not $gh) {
        if ($DryRun) {
            Write-Host '[dry-run] gh nao encontrado; ofereceria: winget install --id GitHub.cli -e, depois gh auth login'
        } else {
            Write-Host 'O GitHub CLI (gh) nao esta instalado. Ele baixa o APK sozinho.'
            Write-Host "Sem ele: Actions > Android APK > ultima execucao verde > Artifacts > $Artifact, descompacte e rode com -Apk <caminho>."
            $ok = Ask 'Instalar agora com "winget install --id GitHub.cli -e"? (s/N)'
            if ($ok -notmatch '^(s|sim)$') { Write-Host 'Cancelado.'; exit 3 }
            $winget = if ($WingetPath) { $WingetPath } else { (Get-Command winget -ErrorAction SilentlyContinue)?.Source }
            if (-not $winget) { Fail 'winget nao encontrado. Instale o "Instalador de Aplicativo" pela Microsoft Store ou baixe o gh em cli.github.com.' }
            & $winget install --id GitHub.cli -e
            if ($LASTEXITCODE -ne 0) { Fail "winget falhou (codigo $LASTEXITCODE)." }
            $gh = Resolve-Gh
            if (-not $gh) { Fail 'gh instalado, mas nao achado neste terminal. Feche e abra o PowerShell e rode de novo.' }
            Write-Host 'Agora faca login no GitHub (abre o navegador; o token fica com o gh, este script nao o le).'
            & $gh auth login
            if ($LASTEXITCODE -ne 0) { Fail 'gh auth login nao concluiu.' }
        }
    }
    if ($gh) {
        & $gh auth status *> $null
        if ($LASTEXITCODE -ne 0) {
            if ($DryRun) { Write-Host '[dry-run] gh sem login; pediria gh auth login' }
            else {
                Write-Host 'O gh nao esta autenticado. Abrindo gh auth login.'
                & $gh auth login
                if ($LASTEXITCODE -ne 0) { Fail 'gh auth login nao concluiu (ou use -Apk <caminho>).' }
            }
        }
        $limit = if ($Pick) { 5 } else { 1 }
        $ghArgs = @('run', 'list', '--repo', $Repo, '--workflow', 'android.yml', '--status', 'success',
            '--limit', "$limit", '--json', 'databaseId,headBranch,headSha,createdAt')
        if ($Branch) { $ghArgs += @('--branch', $Branch) }
        $raw = & $gh @ghArgs
        if ($LASTEXITCODE -ne 0) { Fail 'gh run list falhou.' }
        $runs = @(("$raw" | ConvertFrom-Json))
        if ($runs.Count -eq 0) {
            $onde = if ($Branch) { " na branch $Branch" } else { '' }
            Fail "Nenhuma execucao verde do android.yml$onde. Dispare em Actions > Android APK > Run workflow."
        }
        $run = $runs[0]
        if ($Pick) {
            Write-Host 'Execucoes verdes do android.yml:'
            for ($i = 0; $i -lt $runs.Count; $i++) {
                $r = $runs[$i]
                $sha = "$($r.headSha)"; if ($sha.Length -gt 7) { $sha = $sha.Substring(0, 7) }
                Write-Host ("  {0}) {1}  {2}  {3}  (run {4})" -f ($i + 1), $r.headBranch, (Format-When $r.createdAt), $sha, $r.databaseId)
            }
            $n = Ask "Numero da execucao (1-$($runs.Count))"
            $k = 0
            if (-not [int]::TryParse($n, [ref]$k) -or $k -lt 1 -or $k -gt $runs.Count) { Write-Host 'Cancelado.'; exit 3 }
            $run = $runs[$k - 1]
        }
        $runId = "$($run.databaseId)"
        $script:ApkRun = $run
        Write-Host "Execucao $runId ($($run.headBranch), $(Format-When $run.createdAt))"
        $dest = Join-Path $BuildDir "run-$runId"
        $Apk = Join-Path $dest 'RotaBrava.apk'
        if ((Test-Path $Apk) -and ((Test-ApkSha $Apk) -eq $true)) {
            Write-Host "APK ja baixado e com SHA-256 valido; nao baixo de novo."
        } elseif ($DryRun) {
            Write-Host "[dry-run] gh run download $runId --repo $Repo --name $Artifact --dir $dest"
        } else {
            if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
            & $gh run download $runId --repo $Repo --name $Artifact --dir $dest
            if ($LASTEXITCODE -ne 0) { Fail "Falha ao baixar o artefato $Artifact da execucao $runId." }
            if (-not (Test-Path $Apk)) { Fail "O artefato nao trouxe RotaBrava.apk ($dest)." }
            $v = Test-ApkSha $Apk
            if ($null -eq $v) { Fail 'O artefato nao trouxe RotaBrava.apk.sha256; nao da para conferir.' }
            if (-not $v) { Remove-Item $dest -Recurse -Force; Fail 'SHA-256 do APK nao confere com o do Actions. Download apagado.' }
            Write-Host 'SHA-256 do APK confere.'
        }
    } else {
        $Apk = Join-Path $BuildDir 'run-<id>/RotaBrava.apk'
    }
}
Write-Host "APK: $Apk"

# ---------- 3. Aparelhos ----------
function Get-Props([string]$serial) {
    $p = @{}
    foreach ($line in ((Adb -s $serial shell getprop) -split "`r?`n")) {
        if ($line -match '^\[([^\]]+)\]:\s*\[(.*)\]\s*$') { $p[$Matches[1]] = $Matches[2] }
    }
    return $p
}
function Get-Prop($props, [string]$key) { if ($props.ContainsKey($key)) { return $props[$key] } return '' }

function Get-Devices {
    $list = Adb devices
    $ready = @(); $bad = @()
    foreach ($line in ($list -split "`r?`n")) {
        if ($line -notmatch '^(\S+)\s+(device|unauthorized|offline|no permissions.*)$') { continue }
        $s = $Matches[1]; $st = $Matches[2]
        if ($s -like 'emulator-*') { Write-Host "  (ignorado: emulador $s)"; continue }
        if ($st -ne 'device') { $bad += [pscustomobject]@{ Serial = $s; State = $st }; continue }
        $props = Get-Props $s
        if ((Get-Prop $props 'ro.kernel.qemu') -eq '1') { Write-Host "  (ignorado: emulador $s)"; continue }
        $ver = ''
        $dump = Adb -s $s shell dumpsys package $Package
        if ($dump -match 'versionCode=(\d+)') {
            $ver = "versionCode $($Matches[1])"
            if ($dump -match 'versionName=(\S+)') { $ver = "$($Matches[1]) ($ver)" }
        }
        $ready += [pscustomobject]@{
            Serial = $s
            Maker = Get-Prop $props 'ro.product.manufacturer'
            Model = Get-Prop $props 'ro.product.model'
            Android = Get-Prop $props 'ro.build.version.release'
            Abi = Get-Prop $props 'ro.product.cpu.abi'
            Installed = $ver
        }
    }
    return [pscustomobject]@{ Ready = $ready; Bad = $bad }
}

$UsbHelp = @"
Para ligar a depuracao USB:
  1. No aparelho: Configuracoes > Sobre o telefone (ou tablet) > Informacoes do software > toque 7 vezes em "Numero de compilacao".
  2. Configuracoes > Opcoes do desenvolvedor > ligue "Depuracao USB".
  3. Ligue o cabo USB (de dados, nao so de carga) e escolha "Transferir arquivos" se perguntar.
  4. Desbloqueie a tela e aceite "Permitir depuracao USB" para este computador.
"@

Step 'Procurando aparelhos fisicos (adb devices)'
$found = $null
if (-not $script:HasAdb) {
    Write-Host '[dry-run] sem adb; nao da para listar aparelhos.'
} else {
    $deadline = (Get-Date).AddSeconds($WaitSeconds)
    $shownHelp = $false
    while ($true) {
        $found = Get-Devices
        if (@($found.Ready).Count -gt 0 -or $DryRun -or (Get-Date) -ge $deadline) { break }
        if (-not $shownHelp) {
            Write-Host "Nenhum aparelho pronto. Esperando ate $WaitSeconds s..."
            Write-Host $UsbHelp
            $shownHelp = $true
        }
        Start-Sleep -Seconds 3
    }
    foreach ($b in $found.Bad) {
        if ($b.State -eq 'unauthorized') {
            Write-Warning "$($b.Serial): nao autorizado. Desbloqueie a tela e toque em ""Permitir"" na janela de depuracao USB (marque ""Sempre permitir"")."
        } elseif ($b.State -eq 'offline') {
            Write-Warning "$($b.Serial): offline. Tire e ponha o cabo; se continuar, rode ""adb kill-server"" e tente de novo."
        } else {
            Write-Warning "$($b.Serial): $($b.State). Troque a porta ou o cabo USB."
        }
    }
}
$ready = @(if ($found) { $found.Ready })
if ($ready.Count -eq 0 -and $script:HasAdb -and -not $DryRun) {
    Write-Host "`nNenhum aparelho fisico pronto."
    Write-Host $UsbHelp
    exit 2
}
for ($i = 0; $i -lt $ready.Count; $i++) {
    $d = $ready[$i]
    $inst = if ($d.Installed) { $d.Installed } else { 'nao instalado' }
    $warn = if ($d.Abi -ne $WantAbi) { "  << ABI $($d.Abi): o APK e so $WantAbi, sera pulado" } else { '' }
    Write-Host ("  {0}) {1} {2} {3}  Android {4}  {5}  Rota Brava: {6}{7}" -f ($i + 1), $d.Serial, $d.Maker, $d.Model, $d.Android, $d.Abi, $inst, $warn)
}

# ---------- 4. Escolha ----------
$targets = @()
if ($Device) {
    $targets = @($ready | Where-Object { $_.Serial -eq $Device })
    if ($targets.Count -eq 0 -and -not $DryRun) { Fail "Aparelho $Device nao esta pronto (veja a lista acima)." 2 }
    if ($targets.Count -eq 0) { $targets = @([pscustomobject]@{ Serial = $Device; Maker = ''; Model = ''; Android = ''; Abi = $WantAbi; Installed = '' }) }
} elseif ($All -or $DryRun) {
    $targets = @($ready)
} elseif ($ready.Count -eq 1) {
    $ok = Ask "Instalar em $($ready[0].Maker) $($ready[0].Model) ($($ready[0].Serial))? (S/n)"
    if ($ok -match '^(n|nao)$') { Write-Host 'Cancelado.'; exit 3 }
    $targets = @($ready)
} else {
    Write-Host "  $($ready.Count + 1)) todos"
    $n = Ask "Numero do aparelho (1-$($ready.Count + 1), Enter cancela)"
    $k = 0
    if (-not [int]::TryParse($n, [ref]$k) -or $k -lt 1 -or $k -gt $ready.Count + 1) { Write-Host 'Cancelado.'; exit 3 }
    $targets = @(if ($k -eq $ready.Count + 1) { $ready } else { $ready[$k - 1] })
}

# ---------- 5. Instalar e abrir ----------
if ($DryRun) {
    if ($targets.Count -eq 0) { $targets = @([pscustomobject]@{ Serial = '<aparelho>'; Abi = $WantAbi }) }
    foreach ($t in $targets) {
        Write-Host "[dry-run] adb -s $($t.Serial) install -r `"$Apk`""
        if ($Perf) { Write-Host "[dry-run] adb -s $($t.Serial) logcat -G 4M; logcat -c" }
        if (-not $NoLaunch) { Write-Host "[dry-run] adb -s $($t.Serial) shell monkey -p $Package -c android.intent.category.LAUNCHER 1" }
        if ($Perf) { Write-Host "[dry-run] adb -s $($t.Serial) logcat -d -v time --pid=<pid do jogo> (linhas RB_PERF por $PerfSeconds s)" }
    }
    Write-Host '[dry-run] nada foi instalado.'
    exit 0
}

## M1-P2r2: override de medicao esquecido no tablet faria o jogo abrir direto na vila com o bot. Avisa e apaga.
function Clear-StaleOverride([string]$serial) {
    $null = Adb -s $serial shell ls $OverrideFile
    if ($script:AdbExit -ne 0) { return }
    Write-Warning "Ha um rb_override.json esquecido no aparelho $serial ($OverrideFile): sobra de uma medicao interrompida."
    $a = Ask 'Apagar agora? (S/n)'
    if ($a -match '^(n|nao)$') { Write-Host '  mantido (o jogo ignora o arquivo depois de 2 h).'; return }
    $null = Adb -s $serial shell rm -f $OverrideFile
    Write-Host '  apagado.'
}
function New-OverrideFile([System.Collections.IDictionary]$cfg, [string]$dir, [string]$label, [int]$validSeconds) {
    $cfg['expires'] = [int64]([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + $validSeconds)
    $tmp = Join-Path $dir "rb_override-$label.json"
    ($cfg | ConvertTo-Json -Compress) | Set-Content -Path $tmp -NoNewline
    return $tmp
}
function Install-One($t) {
    if ($t.Abi -ne $WantAbi) { return "pulado (ABI $($t.Abi), o APK e so $WantAbi)" }
    Step "Instalando em $($t.Serial) (adb install -r)"
    $res = Adb -s $t.Serial install -r $Apk
    Write-Host $res.Trim()
    $okInst = ($script:AdbExit -eq 0 -and $res -match 'Success')
    if (-not $okInst -and $res -match 'INSTALL_FAILED_UPDATE_INCOMPATIBLE|signatures do not match|INSTALL_FAILED_SHARED_USER_INCOMPATIBLE') {
        Write-Warning @"
A build instalada em $($t.Serial) foi assinada com outra chave (acontece quando o Actions usa keystore temporaria).
Para instalar esta, e preciso DESINSTALAR a anterior. Isso APAGA O SAVE do jogo neste aparelho
(missoes, emblemas e opcoes). Nao ha como recuperar.
"@
        $ok = Ask 'Digite APAGAR para desinstalar e reinstalar, ou Enter para pular este aparelho'
        if ($ok -cne 'APAGAR') { return 'pulado (assinatura diferente, nada mudou)' }
        Write-Host (Adb -s $t.Serial uninstall $Package).Trim()
        $res = Adb -s $t.Serial install $Apk
        Write-Host $res.Trim()
        $okInst = ($script:AdbExit -eq 0 -and $res -match 'Success')
        if ($okInst) { Write-Host 'Reinstalado (save anterior apagado).' }
    }
    if (-not $okInst) { return "falhou (adb codigo $script:AdbExit)" }
    Clear-StaleOverride $t.Serial
    if ($Perf) {
        $null = Adb -s $t.Serial logcat -G 4M   # buffer maior (alguns Xiaomi vem com 256K); nao precisa de root; falha e ignorada
        $null = Adb -s $t.Serial logcat -c
        # liga a medicao de render no jogo (so com override); apagado no fim do -Perf
        $pd = if ($PerfDir) { $PerfDir } else { Join-Path $Root 'logs' }; New-Item -ItemType Directory -Force -Path $pd | Out-Null
        $tmp = New-OverrideFile ([ordered]@{ measure = $true }) $pd 'measure' ($PerfSeconds + 3600)
        $null = Adb -s $t.Serial push $tmp $OverrideFile
        Remove-Item $tmp -ErrorAction SilentlyContinue
    }
    if (-not $NoLaunch) {
        $null = Adb -s $t.Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1
        if ($script:AdbExit -ne 0) { return 'ok (instalado; nao abriu, abra pelo icone)' }
        return 'ok (instalado e aberto)'
    }
    return 'ok (instalado)'
}

$summary = @()
foreach ($t in $targets) { $summary += [pscustomobject]@{ Serial = $t.Serial; Model = "$($t.Maker) $($t.Model)".Trim(); Result = (Install-One $t) } }

Step 'Resumo'
foreach ($s in $summary) { Write-Host ("  {0} {1}: {2}" -f $s.Serial, $s.Model, $s.Result) }

# ---------- 6. Medicao (-Perf) ----------
# M1-P1c: tudo que pode vir vazio ou com 1 item fica em @() (StrictMode: $null.Count e escalar.Count quebram).
# O logcat e lido SEM filtro de tag (o print() da Godot sai com a tag "godot", mas nao dependemos disso) e filtrado
# aqui por RB_PERF. As linhas ja vistas ficam num conjunto: se o buffer do aparelho girar entre leituras, nada repete.
$PerfFile = "/sdcard/Android/data/$Package/files/rb_perf.log"  # igual a perf_log.android_file em quality_profiles.json
$M1P1Commit = '6bb3653'  # merge do M1-P1 em feature/rb-r1-reorientacao: APK sem ele nao escreve RB_PERF
$script:ApkRun = if (Test-Path variable:script:ApkRun) { $script:ApkRun } else { $null }
function Get-GamePid([string]$serial) {
    $p = "$(Adb -s $serial shell pidof $Package)".Trim()
    if ($script:AdbExit -eq 0 -and $p -match '^\d+') { return ($p -split '\s+')[0] }
    return ''
}
function Read-LogLines([string]$serial) {
    $raw = Adb -s $serial logcat -d -v time
    return @("$raw" -split "`r?`n" | Where-Object { $_ -ne '' })
}
function Show-NoLinesDiagnosis($m) {
    $all = @(Read-LogLines $m.Serial)
    $tag = @($all | Where-Object { $_ -match '[ /]godot\s*[(:]' })
    Write-Host ("    logcat: {0} linhas, {1} com a tag godot" -f $all.Count, $tag.Count)
    $fileNote = if ($m.FileSeen) { 'existe, mas sem linhas RB_PERF' } else { 'nao encontrado (o jogo ainda nao gravou, ou o aparelho nao deixa o adb ler)' }
    Write-Host "    arquivo $PerfFile : $fileNote"
    $gpid = Get-GamePid $m.Serial
    if ($gpid) {
        Write-Host "    processo $Package vivo (pid $gpid); ultimas 15 linhas dele:"
        $mine = @("$(Adb -s $m.Serial logcat -d --pid=$gpid -v time)" -split "`r?`n" | Where-Object { $_ -ne '' })
        foreach ($l in @($mine | Select-Object -Last 15)) { Write-Host "      $l" }
    } else {
        Write-Host "    processo $Package NAO esta rodando (pidof vazio): o jogo fechou ou nao abriu."
    }
    $dump = "$(Adb -s $m.Serial shell dumpsys package $Package)"
    $vc = if ($dump -match 'versionCode=(\d+)') { $Matches[1] } else { '?' }
    Write-Host "    versionCode instalado: $vc"
    if ($null -eq $script:ApkRun) {
        Write-Host '    APK local (-Apk): sem execucao do Actions para conferir se contem o M1-P1.'
        return
    }
    $run = $script:ApkRun
    $sha = "$($run.headSha)"
    Write-Host ("    APK da execucao {0} ({1}, commit {2})" -f $run.databaseId, $run.headBranch, $sha.Substring(0, [math]::Min(7, $sha.Length)))
    $ghExe = Get-Variable gh -Scope Script -ValueOnly -ErrorAction SilentlyContinue
    if (-not $ghExe) { Write-Host '    sem gh: nao deu para conferir se o commit contem o M1-P1.'; return }
    $st = "$(& $ghExe api "repos/$Repo/compare/$M1P1Commit...$sha" --jq .status 2>$null)".Trim()
    if ($st -eq 'ahead' -or $st -eq 'identical') { Write-Host "    o commit contem o M1-P1 ($M1P1Commit): o jogo deveria escrever RB_PERF." }
    elseif ($st -eq 'behind' -or $st -eq 'diverged') { Write-Host "    este APK e anterior ao M1-P1 (commit sem $M1P1Commit): ele nao escreve RB_PERF. Gere um APK novo." -ForegroundColor Yellow }
    else { Write-Host "    nao deu para comparar com $M1P1Commit (gh api respondeu '$st')." }
}
## M1-P2: so linhas com RB_PERF em MAIUSCULAS (o -match do PowerShell ignora caixa: "rb_perf.log" em mensagem do
## sistema casava e o IndexOf devolvia -1 -> Substring(-1) quebrava o resumo no Redmi).
function Get-PerfTexts([string]$raw) {
    $out = @()
    foreach ($l in @($raw -split "`r?`n")) {
        $i = $l.IndexOf('RB_PERF', [StringComparison]::Ordinal)
        if ($i -ge 0) { $out += $l.Substring($i).Trim() }
    }
    return $out
}
function Show-PerfSummary($m) {
    $lines = @($m.Lines)
    $rows = @($lines | Where-Object { $_ -match '^RB_PERF t=' })
    Write-Host ("  {0} {1}: {2} linhas RB_PERF -> {3}" -f $m.Serial, $m.Model, $rows.Count, $m.File)
    foreach ($l in @($lines | Where-Object { $_ -match '^RB_PERF_(INFO|DOWN|OK)' })) { Write-Host "    $l" }
    if ($rows.Count -eq 0) { Show-NoLinesDiagnosis $m; return }
    $num = { param($k) @($rows | ForEach-Object { if ($_ -match "$k=([\d.]+)") { [double]$Matches[1] } }) }
    $avg = (@(& $num 'fps_avg') | Measure-Object -Average).Average
    $min = (@(& $num 'fps_min') | Measure-Object -Minimum).Minimum
    $p95 = (@(& $num 'p95_ms') | Measure-Object -Maximum).Maximum
    $below = @(@(& $num 'fps_avg') | Where-Object { $_ -lt 27 }).Count
    $levels = (@($rows | ForEach-Object { if ($_ -match 'level=(\w+)') { $Matches[1] } }) | Select-Object -Unique) -join ', '
    Write-Host ("    fps medio {0:N1} | pior fps {1:N1} | pior p95 {2:N1} ms | janelas abaixo de 27 fps: {3} de {4} | niveis: {5}" -f $avg, $min, $p95, $below, $rows.Count, $levels)
}
if ($Perf) {
    $okDev = @($summary | Where-Object { $_.Result -like 'ok*' })
    if ($okDev.Count -gt 0) {
        Step "Medicao: lendo RB_PERF por $PerfSeconds s (Ctrl+C para antes). Jogue a intro e uns 2 min na vila."
        $logs = if ($PerfDir) { $PerfDir } else { Join-Path $Root 'logs' }; New-Item -ItemType Directory -Force -Path $logs | Out-Null
        $stamp = Get-Date -Format 'yyyyMMdd-HHmm'
        $meas = @($okDev | ForEach-Object {
            $name = ($_.Model -replace '[^\w.-]+', '_')
            [pscustomobject]@{ Serial = $_.Serial; Model = $_.Model; File = (Join-Path $logs "perf-$name-$stamp.txt")
                Lines = [System.Collections.Generic.List[string]]::new(); FileSeen = $false; Seen = [System.Collections.Generic.HashSet[string]]::new() }
        })
        $end = (Get-Date).AddSeconds($PerfSeconds)
        try {
            do {
                foreach ($m in $meas) {
                    $gpid = Get-GamePid $m.Serial
                    $raw = if ($gpid) { Adb -s $m.Serial logcat -d -v time --pid=$gpid } else { Adb -s $m.Serial logcat -d -v time }
                    # copia em arquivo que o jogo grava na pasta externa do app (funciona em APK release, sem run-as)
                    $fileRaw = Adb -s $m.Serial shell cat $PerfFile
                    if ($script:AdbExit -ne 0) { $fileRaw = '' } else { $m.FileSeen = $true }
                    foreach ($text in @(Get-PerfTexts "$raw`n$fileRaw")) {
                        if (-not $m.Seen.Add($text)) { continue }
                        Write-Host ("  [{0}] {1}" -f $m.Model, $text)
                        Add-Content -Path $m.File -Value $text
                        $m.Lines.Add($text)
                    }
                }
                if ((Get-Date) -ge $end) { break }
                Start-Sleep -Seconds ([math]::Max(1, $PerfPoll))
            } while ((Get-Date) -lt $end)
        } finally {
            foreach ($m in $meas) { $null = Adb -s $m.Serial shell rm -f $OverrideFile }
            Step 'Resumo da medicao'
            foreach ($m in $meas) { Show-PerfSummary $m }
        }
    }
}

# ---------- 7. Varredura (-PerfSweep, M1-P2) ----------
# M1-P3: escada sobre o nivel minimo (a varredura do M1-P2 mostrou GPU no limite; sombra, grama e escala rendem)
$DefaultSweep = @(
    [ordered]@{ label = 'minimo'; level = 'minimo' },
    [ordered]@{ label = 'minimo_escala042'; level = 'minimo'; scale = 0.42 },
    [ordered]@{ label = 'minimo_escala035'; level = 'minimo'; scale = 0.35 },
    [ordered]@{ label = 'minimo_far40'; level = 'minimo'; far = 40 },
    [ordered]@{ label = 'minimo_far30'; level = 'minimo'; far = 30 }
)
# M1-P4: -SweepPreset lod compara o minimo sem e com o LOD do cenario em pedacos (chave lod_static, lida pela Quality
# em static_lod_enabled()). Duas rodadas alternadas para ver o ruido entre medidas iguais.
$LodSweep = @(
    [ordered]@{ label = 'minimo_sem_lod'; level = 'minimo'; lod_static = $false },
    [ordered]@{ label = 'minimo_lod'; level = 'minimo'; lod_static = $true },
    [ordered]@{ label = 'minimo_sem_lod_2'; level = 'minimo'; lod_static = $false },
    [ordered]@{ label = 'minimo_lod_2'; level = 'minimo'; lod_static = $true }
)
function Get-SweepStats([string[]]$rows, [int]$fromT) {
    $use = @($rows | Where-Object { $_ -cmatch '^RB_PERF t=(\d+)' -and [int]$Matches[1] -gt $fromT })
    $val = { param($k) @($use | ForEach-Object { if ($_ -match " $k=([\d.]+)") { [double]$Matches[1] } }) }
    $avg = { param($k) $v = @(& $val $k); if ($v.Count -eq 0) { $null } else { ($v | Measure-Object -Average).Average } }
    $mn = @(& $val 'fps_min')
    $px = @(& $val 'p95_ms')
    return [pscustomobject]@{ N = $use.Count; Fps = (& $avg 'fps_avg'); FpsMin = $(if ($mn.Count) { ($mn | Measure-Object -Minimum).Minimum } else { $null })
        P95 = $(if ($px.Count) { ($px | Measure-Object -Maximum).Maximum } else { $null }); Cpu = (& $avg 'cpu_ms'); RCpu = (& $avg 'rcpu_ms')
        RGpu = (& $avg 'rgpu_ms'); Draws = (& $avg 'draws'); Prims = (& $avg 'prims'); Lights = (& $avg 'lights') }
}
function Format-Cell($v, [string]$fmt = '{0:N1}') { if ($null -eq $v) { return '-' }; return ($fmt -f $v) }
if ($PerfSweep) {
    $okDev = @($summary | Where-Object { $_.Result -like 'ok*' })
    $configs = if ($SweepFile) { @((Get-Content $SweepFile -Raw | ConvertFrom-Json)) } elseif ($SweepPreset -eq 'lod') { $LodSweep } else { $DefaultSweep }
    $logs = if ($PerfDir) { $PerfDir } else { Join-Path $Root 'logs' }; New-Item -ItemType Directory -Force -Path $logs | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmm'
    $total = $configs.Count * ($SweepWarmup + $SweepSeconds + 5)
    Step ("Varredura: {0} configuracoes, cerca de {1} min por aparelho. Deixe o tablet na mesa, tela ligada, sem mexer." -f $configs.Count, [math]::Ceiling($total / 60))
    foreach ($dev in $okDev) {
        $name = ($dev.Model -replace '[^\w.-]+', '_')
        $raw = Join-Path $logs "sweep-$name-$stamp.txt"
        $table = @()
        # tela acesa durante toda a varredura (desfeito no finally) e desbloqueada
        $null = Adb -s $dev.Serial shell input keyevent KEYCODE_WAKEUP
        $null = Adb -s $dev.Serial shell svc power stayon usb
        try {
        $win = "$(Adb -s $dev.Serial shell dumpsys window)"
        if ($win -match 'mDreamingLockscreen=true|isKeyguardShowing=true|mShowingLockscreen=true') {
            Write-Warning "A tela de $($dev.Model) esta bloqueada."
            $null = Ask 'Desbloqueie a tela do tablet e tecle Enter'
        }
        foreach ($c in $configs) {
            $cfg = [ordered]@{}
            if ($c -is [System.Collections.IDictionary]) { foreach ($k in @($c.Keys)) { $cfg[$k] = $c[$k] } }
            else { foreach ($pr in $c.PSObject.Properties) { $cfg[$pr.Name] = $pr.Value } }  # -SweepFile (ConvertFrom-Json)
            if (-not $cfg.Contains('start')) { $cfg['start'] = 'vila' }
            if (-not $cfg.Contains('bot')) { $cfg['bot'] = $true }
            $label = if ($cfg.Contains('label')) { "$($cfg['label'])" } else { "cfg$($table.Count + 1)" }
            $tmp = New-OverrideFile $cfg $logs $label ($SweepWarmup + $SweepSeconds + 1800)
            Write-Host ("  [{0}] {1}: {2}" -f $dev.Model, $label, (Get-Content $tmp -Raw))
            $null = Adb -s $dev.Serial shell am force-stop $Package
            $null = Adb -s $dev.Serial push $tmp $OverrideFile
            if ($script:AdbExit -ne 0) { Write-Host "    adb push falhou; pulando $label"; continue }
            $null = Adb -s $dev.Serial shell monkey -p $Package -c android.intent.category.LAUNCHER 1
            Start-Sleep -Seconds $SweepWarmup
            $gpid = Get-GamePid $dev.Serial
            $act = "$(Adb -s $dev.Serial shell dumpsys activity activities)"
            if (-not $gpid) { Write-Warning "    $label : o jogo nao esta rodando (pidof vazio)." }
            elseif ($act -notmatch "(mResumedActivity|topResumedActivity)[^\r\n]*$([regex]::Escape($Package))") { Write-Warning "    $label : o jogo nao esta em primeiro plano (tela apagou ou outro app por cima)." }
            Start-Sleep -Seconds $SweepSeconds
            $rows = @(Get-PerfTexts "$(Adb -s $dev.Serial shell cat $PerfFile)")
            Add-Content -Path $raw -Value (@("## $label") + $rows)
            $st = Get-SweepStats $rows $SweepWarmup
            $table += [pscustomobject]@{ Label = $label; Stats = $st }
            if ($st.N -eq 0) { Write-Host "    AVISO: $label terminou com 0 janelas medidas: este degrau nao vale (o jogo nao gravou RB_PERF depois do aquecimento)." -ForegroundColor Yellow }
            Write-Host ("    {0} janelas | fps {1} | pior {2} | p95 {3} ms | cpu {4} | render cpu {5} | gpu {6} ms" -f $st.N, (Format-Cell $st.Fps), (Format-Cell $st.FpsMin), (Format-Cell $st.P95), (Format-Cell $st.Cpu), (Format-Cell $st.RCpu), (Format-Cell $st.RGpu))
            Remove-Item $tmp -ErrorAction SilentlyContinue
        }
        } finally {
            # sempre: tira o override (senao a crianca abre o jogo na vila com o bot) e devolve a tela ao normal
            $null = Adb -s $dev.Serial shell am force-stop $Package
            $null = Adb -s $dev.Serial shell rm -f $OverrideFile
            $null = Adb -s $dev.Serial shell svc power stayon false
        }
        $md = @("# Varredura $($dev.Model) $stamp", '', "Aquecimento $SweepWarmup s, medicao $SweepSeconds s por configuracao (vila, bot).", '',
            '| config | janelas | fps medio | pior fps | pior p95 ms | cpu ms | render cpu ms | gpu ms | draws | prims | luzes |',
            '|---|---|---|---|---|---|---|---|---|---|---|')
        foreach ($row in $table) {
            $t = $row.Stats
            $md += ('| {0} | {1} | {2} | {3} | {4} | {5} | {6} | {7} | {8} | {9} | {10} |' -f $row.Label, $t.N, (Format-Cell $t.Fps), (Format-Cell $t.FpsMin),
                (Format-Cell $t.P95), (Format-Cell $t.Cpu), (Format-Cell $t.RCpu), (Format-Cell $t.RGpu), (Format-Cell $t.Draws '{0:N0}'), (Format-Cell $t.Prims '{0:N0}'), (Format-Cell $t.Lights '{0:N0}'))
        }
        $mdFile = Join-Path $logs "sweep-$name-$stamp.md"
        Set-Content -Path $mdFile -Value $md
        Step "Tabela: $mdFile (linhas brutas em $raw)"
        $md | ForEach-Object { Write-Host "  $_" }
    }
}
if (@($summary | Where-Object { $_.Result -notlike 'ok*' }).Count -gt 0) { exit 4 }
Write-Host "`nPronto." -ForegroundColor Green
exit 0
