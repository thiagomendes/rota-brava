# Stub de adb para tools/tests/android-install.Tests.ps1. Cenario em $env:RB_STUB_DIR.
$d = $env:RB_STUB_DIR
Add-Content (Join-Path $d 'adb.log') ($args -join ' ')
function Read-Scenario([string]$name, [string]$default = '') {
    $p = Join-Path $d $name
    if (Test-Path $p) { Get-Content $p -Raw } else { $default }
}
if ($args[0] -eq 'devices') { Write-Output 'List of devices attached'; Write-Output (Read-Scenario 'devices.txt'); exit 0 }
if ($args[0] -eq '-s') {
    $s = $args[1]; $rest = @($args[2..($args.Count - 1)])
    switch ($rest[0]) {
        'shell' {
            if ($rest[1] -eq 'getprop') { Write-Output (Read-Scenario "props-$s.txt"); exit 0 }
            if ($rest[1] -eq 'dumpsys' -and $rest[2] -eq 'window') { Write-Output (Read-Scenario "window-$s.txt" 'mDreamingLockscreen=false'); exit 0 }
            if ($rest[1] -eq 'dumpsys' -and $rest[2] -eq 'activity') { Write-Output (Read-Scenario "activity-$s.txt" 'topResumedActivity=ActivityRecord{1 u0 com.thiagomendes.rotabrava/com.godot.game.GodotApp t9}'); exit 0 }
            if ($rest[1] -eq 'dumpsys') { Write-Output (Read-Scenario "dumpsys-$s.txt" 'Unable to find package'); exit 0 }
            if ($rest[1] -eq 'ls') { if (Test-Path (Join-Path $d "devoverride-$s.txt")) { Write-Output $rest[2]; exit 0 }; Write-Output 'No such file or directory'; exit 1 }
            if ($rest[1] -eq 'input' -or $rest[1] -eq 'svc') { exit 0 }
            if ($rest[1] -eq 'sleep') { Start-Sleep -Seconds ([int]$rest[2]); exit 0 }
            if ($rest[1] -eq 'cat' -and (Test-Path (Join-Path $d 'pushed.json'))) {
                # varredura: o "jogo" responde conforme o override enviado (sweepfile-<label>.txt)
                $lab = ((Get-Content (Join-Path $d 'pushed.json') -Raw) | ConvertFrom-Json).label
                $f = Join-Path $d "sweepfile-$lab.txt"; if (Test-Path $f) { Write-Output (Get-Content $f -Raw); exit 0 }
            }
            if ($rest[1] -eq 'cat') { $f = Join-Path $d "perffile-$s.txt"; if (Test-Path $f) { Write-Output (Get-Content $f -Raw); exit 0 }; Write-Output 'No such file or directory'; exit 1 }
            if ($rest[1] -eq 'am' -or $rest[1] -eq 'rm') { exit 0 }
            if ($rest[1] -eq 'pidof' -and (Test-Path (Join-Path $d "hang-pidof.txt"))) { Start-Sleep -Seconds 20; exit 0 }
            if ($rest[1] -eq 'pidof') { $p = Read-Scenario "pidof-$s.txt"; if ($p) { Write-Output $p; exit 0 }; exit 1 }
            if ($rest[1] -eq 'monkey') { Write-Output 'Events injected: 1'; exit 0 }
        }
        'install' {
            $f = Join-Path $d "install-$s.txt"
            Write-Output 'Performing Streamed Install'
            if ((Test-Path $f) -and $rest[1] -eq '-r') { Write-Output (Get-Content $f -Raw); exit 1 }
            Write-Output 'Success'; exit 0
        }
        'uninstall' { Write-Output 'Success'; exit 0 }
        'push' { Copy-Item $rest[1] (Join-Path $d 'pushed.json'); Add-Content (Join-Path $d 'pushed.log') (Get-Content $rest[1] -Raw); Write-Output '1 file pushed'; exit 0 }
        'logcat' {
            if ($rest[1] -eq '-c' -or $rest[1] -eq '-G') { exit 0 }
            if (@($rest | Where-Object { "$_" -like '--pid=*' }).Count -gt 0) { Write-Output (Read-Scenario "logcat-pid-$s.txt" (Read-Scenario "logcat-$s.txt")); exit 0 }
            Write-Output (Read-Scenario "logcat-$s.txt"); exit 0
        }
    }
}
Write-Output "stub adb: comando nao previsto: $($args -join ' ')"; exit 1
