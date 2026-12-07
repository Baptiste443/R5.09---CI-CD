# ---------------------------------------------------------------------------
# Windows : (re)lance le runner SHELL en arrière-plan, sous l'utilisateur courant.
#
# Pourquoi pas un service Windows ? Un service tourne en LocalSystem, qui n'a pas
# accès à Docker Desktop (groupe docker-users). Lancé par l'utilisateur, le runner
# utilise le même Docker que lui, sans droits administrateur.
#
# À relancer après chaque redémarrage du PC :
#   powershell -ExecutionPolicy Bypass -File infra\runners\start-shell-runner-windows.ps1
# Journal : %USERPROFILE%\gitlab-runner\runner.log
# ---------------------------------------------------------------------------
$ErrorActionPreference = "Stop"
$dir = Join-Path $env:USERPROFILE "gitlab-runner"
$exe = Join-Path $dir "gitlab-runner.exe"
$conf = Join-Path $dir "config.toml"

if (-not (Test-Path $exe) -or -not (Test-Path $conf)) {
    Write-Host "Runner non installé : l'installer et l'enregistrer d'abord (gitlab-runner register)."
    exit 1
}

# Un seul runner shell à la fois.
Get-Process gitlab-runner -ErrorAction SilentlyContinue | Stop-Process -Force

Start-Process -FilePath $exe `
    -ArgumentList "run", "--config", "`"$conf`"", "--working-directory", "`"$dir`"" `
    -WorkingDirectory $dir -WindowStyle Hidden `
    -RedirectStandardOutput (Join-Path $dir "runner.log") `
    -RedirectStandardError (Join-Path $dir "runner-err.log")

Start-Sleep -Seconds 2
if (Get-Process gitlab-runner -ErrorAction SilentlyContinue) {
    Write-Host "   runner shell Windows démarré (journal : $dir\runner-err.log)"
} else {
    Write-Host "   échec du démarrage, voir $dir\runner-err.log"
    exit 1
}
