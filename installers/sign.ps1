<#
  BSI Remote — assinatura digital Authenticode (opcional).

  Usa o certificado de assinatura de código em PFX vindo das variáveis de
  ambiente (secrets do GitHub Actions):
    WINDOWS_PFX_BASE64    conteúdo do .pfx em base64
    WINDOWS_PFX_PASSWORD  senha do .pfx
  Sem certificado configurado, apenas avisa e não faz nada (build não falha).

  Exemplos:
    ./sign.ps1 -Path dist/app                       # todos .exe/.dll da pasta
    ./sign.ps1 -Path out -Filter BSI-Remote-Setup.exe
#>
param(
  [Parameter(Mandatory = $true)][string]$Path,
  [string]$Filter = '*',
  [string]$TimestampUrl = 'http://timestamp.digicert.com'
)
$ErrorActionPreference = 'Stop'

if (-not $env:WINDOWS_PFX_BASE64) {
  Write-Host "Assinatura: certificado não configurado (WINDOWS_PFX_BASE64) — pulando."
  exit 0
}

$signtool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\signtool.exe" |
  Sort-Object FullName -Descending | Select-Object -First 1
if (-not $signtool) { throw 'signtool.exe não encontrado (Windows SDK).' }

$pfx = Join-Path $env:RUNNER_TEMP 'bsi-codesign.pfx'
[IO.File]::WriteAllBytes($pfx, [Convert]::FromBase64String($env:WINDOWS_PFX_BASE64))
try {
  $files = Get-ChildItem -Path $Path -Recurse -File -Include '*.exe', '*.dll' |
    Where-Object { $_.Name -like $Filter -and $_.FullName -notmatch 'usbmmidd' }
  foreach ($f in $files) {
    if ((Get-AuthenticodeSignature $f.FullName).Status -eq 'Valid') { continue }
    & $signtool.FullName sign /fd sha256 /tr $TimestampUrl /td sha256 `
      /f $pfx /p $env:WINDOWS_PFX_PASSWORD /d 'BSI Remote' /du 'https://suporte.bsitecnologia.com.br' $f.FullName
    if ($LASTEXITCODE -ne 0) { throw "Falha ao assinar $($f.FullName)" }
    Write-Host "assinado: $($f.Name)"
  }
} finally {
  Remove-Item -Force $pfx -ErrorAction SilentlyContinue
}
