# ---------------------------------------------------------------------------
# Windows : lance ci/smoke-test.sh avec le bash fourni par Git for Windows.
# Utilise par le job test:integration quand le runner shell est sous Windows.
# Le code de sortie du test est renvoye tel quel (0 = tout passe).
# ---------------------------------------------------------------------------
$git = (Get-Command git -ErrorAction Stop).Source
$candidates = @(
    (Join-Path (Split-Path (Split-Path $git)) "bin\bash.exe"),               # ...\Git\cmd\git.exe
    (Join-Path (Split-Path (Split-Path (Split-Path $git))) "bin\bash.exe"),  # ...\Git\mingw64\bin\git.exe
    "C:\Program Files\Git\bin\bash.exe"
)
$bash = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $bash) {
    Write-Host "bash introuvable : installer Git for Windows (https://git-scm.com)."
    exit 1
}

& $bash ci/smoke-test.sh
exit $LASTEXITCODE
