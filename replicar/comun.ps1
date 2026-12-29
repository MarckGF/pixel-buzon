# Funciones compartidas. No se ejecuta solo. (Sin acentos a proposito: PowerShell 5.1 los estropea.)
$ErrorActionPreference = 'Continue'; $ProgressPreference = 'SilentlyContinue'
$Raiz = Split-Path $PSScriptRoot -Parent
$adb  = "$Raiz\herramientas\platform-tools\adb.exe"
$fb   = "$Raiz\herramientas\platform-tools\fastboot.exe"
$Desc = "$Raiz\descargas"
$Tmp  = Join-Path $env:TEMP 'pixel-replicar'; New-Item -ItemType Directory -Force $Tmp | Out-Null
$MagiskCodigo = 30600
# Con Windows en modo UTF-8, PowerShell 5.1 antepone una marca (BOM) a lo que manda por la tuberia y estropea la primera linea.
if ([Console]::InputEncoding.CodePage -eq 65001) { try { [Console]::InputEncoding = New-Object Text.UTF8Encoding($false) } catch {} }

function Paso($t)  { Write-Host "`n>> $t" -ForegroundColor Cyan }
function Bien($t)  { Write-Host "   [OK] $t" -ForegroundColor Green }
function Aviso($t) { Write-Host "   [!]  $t" -ForegroundColor Yellow }
function Alto($t)  { Write-Host "`n   [ALTO] $t`n" -ForegroundColor Red; exit 1 }
function Prop($p)  { "$(& $adb shell getprop $p)".Trim() }
function Fast { & $fb @args 2>&1 | ForEach-Object { "$_" } }

function Confirmar($palabra, $texto) {
  Write-Host "`n   $texto" -ForegroundColor Yellow
  if ((Read-Host "   Escribe $palabra para seguir (cualquier otra cosa cancela)") -cne $palabra) { Alto 'Cancelado. No se ha cambiado nada.' }
}

# Exige un solo telefono conectado, encendido y autorizado.
function Telefono {
  if (-not (Test-Path $adb)) { Alto 'Falta adb. Ejecuta antes 1-preparar-pc.ps1' }
  $l = @(& $adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\S' })
  if ($l.Count -eq 0) { Alto 'No veo ningun telefono. Revisa el cable (que sea de datos), y que la depuracion por USB este activada.' }
  if ($l.Count -gt 1) { Alto 'Hay mas de un telefono conectado. Deja solo el que vas a preparar.' }
  if ($l[0] -match 'unauthorized') { Alto 'El telefono pide permiso en su pantalla: marca "Permitir siempre" y acepta. Luego repite.' }
  if ($l[0] -notmatch '\sdevice$') { Alto "Estado inesperado: $($l[0])" }
}

# Ejecuta texto como root. El "#" final absorbe el retorno de carro que anade PowerShell.
function Root([string]$s) { ($s.Replace("`r","") + "`n#") | & $adb shell su }
function TieneRoot { "$(Root 'id -u')".Trim() -eq '0' }

function EsperarAndroid($seg = 240) {
  $t = Get-Date
  while (((Get-Date) - $t).TotalSeconds -lt $seg) {
    if ("$(& $adb get-state 2>$null)" -eq 'device' -and (Prop 'sys.boot_completed') -eq '1') { return $true }
    Start-Sleep 3
  }
  return $false
}
function EsperarFastboot($seg = 60) {
  $t = Get-Date
  while (((Get-Date) - $t).TotalSeconds -lt $seg) { if (& $fb devices) { return $true }; Start-Sleep 2 }
  return $false
}
function Subir($origen, $destino) {   # copia un texto quitando los finales de linea de Windows
  $f = Join-Path $Tmp (Split-Path $destino -Leaf)
  [IO.File]::WriteAllText($f, [IO.File]::ReadAllText($origen).Replace("`r",""), (New-Object Text.UTF8Encoding($false)))
  & $adb push $f $destino 2>$null | Out-Null; Remove-Item $f
}
function IpTelefono { foreach ($i in 'eth0','wlan0') { if ("$(& $adb shell "ip -4 addr show $i 2>/dev/null")" -match 'inet (\d+\.\d+\.\d+\.\d+)') { return $Matches[1] } } }   # con cable, Android apaga el Wi-Fi
# Tras un reinicio queda la pantalla de bloqueo, aunque no haya PIN, y los avisos de Play Protect se abren detras: nadie los ve.
function Despertar { & $adb shell 'input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard' | Out-Null }
function Puerto($ip, $p = 445) {
  $c = New-Object Net.Sockets.TcpClient
  try { return ($c.ConnectAsync($ip, $p).Wait(2000) -and $c.Connected) } catch { return $false } finally { $c.Close() }
}
function Credencial($ip) { Get-ChildItem $Raiz -Filter 'credenciales-*.txt' | Where-Object { (Get-Content $_.FullName -Raw) -match [regex]::Escape("\\$ip\") } | Select-Object -First 1 -ExpandProperty FullName }

# Entra en la carpeta con usuario y clave, escribe un archivo pequeno, lo lee y lo borra. Devuelve '' si todo va bien, o el motivo.
function ProbarCarpeta($ip, $clave) {
  $r = "\\$ip\buzon"; $mia = $false; $f = "$r\prueba-permisos-$PID.txt"
  if (-not (Get-SmbMapping -RemotePath $r -ErrorAction SilentlyContinue)) {
    try { New-SmbMapping -RemotePath $r -UserName 'pixel' -Password $clave -Persistent $false -ErrorAction Stop | Out-Null; $mia = $true }
    catch { return "no deja entrar: $("$($_.Exception.Message)".Trim())" }
  }
  try {
    try { [IO.File]::WriteAllText($f, 'prueba') } catch { return "deja entrar pero no escribir: $($_.Exception.InnerException.Message)" }
    try { if ([IO.File]::ReadAllText($f) -ne 'prueba') { return 'lo escrito no coincide con lo leido' } } catch { return "deja escribir pero no leer: $($_.Exception.InnerException.Message)" }
    try { [IO.File]::Delete($f) } catch { return "deja escribir pero no borrar: $($_.Exception.InnerException.Message)" }
    return ''
  } finally { if ($mia) { Remove-SmbMapping -RemotePath $r -Force -ErrorAction SilentlyContinue | Out-Null } }
}
# Al cambiar la IP (por ejemplo, con el cable de red del dock) no hay archivo para la nueva: vale la clave del mas reciente.
function CredencialAnterior { Get-ChildItem $Raiz -Filter 'credenciales-*.txt' | Where-Object { (Get-Content $_.FullName -Raw) -match '(?m)^Clave:\s*\S' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName }
function LeerClave($cred) { ((Get-Content $cred | Where-Object { $_ -like 'Clave:*' }) -replace '^Clave:\s*').Trim() }
