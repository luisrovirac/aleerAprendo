# Compila la API para Linux x64 y la publica en el servidor (ssh + PM2).
#   .\server\deploy\deploy.ps1 -Server luis@IP_DEL_SERVIDOR
# La primera vez hay que crear antes la base de datos y el .env (ver README).
param(
  [Parameter(Mandatory = $true)][string]$Server,
  [string]$Dir = 'projects/aleer-api',
  [int]$Port = 8085
)
$ErrorActionPreference = 'Stop'
function Assert-Ok([string]$What) {
  if ($LASTEXITCODE -ne 0) { throw "Fallo: $What" }
}

Push-Location (Split-Path $PSScriptRoot)
try {
  New-Item -ItemType Directory -Force build | Out-Null
  dart pub get
  Assert-Ok 'dart pub get'
  dart compile exe bin/server.dart -o build/aleer-api --target-os linux --target-arch x64
  Assert-Ok 'compilar'

  ssh $Server "mkdir -p $Dir && test -f $Dir/.env"
  Assert-Ok "falta $Dir/.env en el servidor (ver README, Desplegar en el servidor)"
  # Se sube con otro nombre: no se puede sobrescribir un binario en ejecucion.
  scp build/aleer-api "${Server}:$Dir/aleer-api.new"
  Assert-Ok 'subir la API'
  scp deploy/ecosystem.config.js "${Server}:$Dir/ecosystem.config.js"
  Assert-Ok 'subir la configuracion de PM2'

  # bash -lc: carga el PATH del usuario (pm2 suele estar en nvm).
  $remote = "cd $Dir && chmod +x aleer-api.new && mv -f aleer-api.new aleer-api && pm2 startOrRestart ecosystem.config.js && pm2 save && sleep 4 && curl -fsS http://127.0.0.1:$Port/health"
  ssh $Server "bash -ilc '$remote'"
  Assert-Ok 'arrancar la API (mira: pm2 logs aleer-api)'
  Write-Host "`nAPI desplegada."
} finally {
  Pop-Location
}
