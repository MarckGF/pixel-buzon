# PASO 8 (OPCIONAL). Muestra en el Pixel los recursos de esta PC. Leer antes PANEL.md.
# No toca el buzon ni las fotos. Se puede repetir: solo cambia lo que haga falta (por ejemplo, si cambio una IP).
. "$PSScriptRoot\comun.ps1"
$pc = "$Raiz\panel\pc"; $exe = "$pc\PanelPixel.exe"; $puerto = 8770; $nombre = 'Panel Pixel'
$D = '/data/adb/pixel-panel'

Telefono
Paso 'Requisitos'
if (([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) { Alto 'Esta ventana es de administrador. Abre una normal: lo que el panel abra heredaria esos permisos.' }
if (-not (TieneRoot)) { Alto 'No hay permiso de superusuario. Abre Magisk > Superusuario y activa "Shell". Luego repite.' }
$ipTel = IpTelefono
if (-not $ipTel) { Alto 'El telefono no tiene red. Conectalo al Wi-Fi y repite.' }
$s = New-Object Net.Sockets.UdpClient
try { $s.Connect($ipTel, 9); $ipPc = $s.Client.LocalEndPoint.Address.ToString() } catch { Alto "Esta PC no tiene red para llegar a $ipTel." } finally { $s.Close() }
if ($ipPc -notmatch '^192\.168\.') { Alto "La IP de esta PC es $ipPc. La app del panel solo acepta redes que empiezan con 192.168. Si usas una VPN, apagala y repite." }
$perfil = Get-NetIPAddress -IPAddress $ipPc | Get-NetConnectionProfile -ErrorAction SilentlyContinue
if ("$($perfil.NetworkCategory)" -ne 'Private') { Alto "La red '$($perfil.Name)' no esta como privada en Windows. Si es la de tu casa: Configuracion > Red e Internet > Propiedades de la red > Red privada. Luego repite." }
Bien "PC $ipPc, telefono $ipTel"
if (Get-Process MSIAfterburner -ErrorAction SilentlyContinue) { Bien 'MSI Afterburner abierto' } else { Aviso 'MSI Afterburner no esta abierto: sin el no hay temperaturas, uso ni potencia (saldra "--").' }
$sac = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState -eq 1
if ($sac) { Aviso 'El Control inteligente de aplicaciones de Windows esta activo y puede bloquear el programa, porque no esta firmado. Ver PANEL.md.' }

Paso 'Programa de la PC'
$corre = @(Get-Process PanelPixel -ErrorAction SilentlyContinue)
if ($corre | Where-Object { $_.Path -ne $exe }) { Alto "Ya hay un panel abierto desde otra carpeta: $($corre[0].Path). Cierralo (icono junto al reloj > Salir del panel) y repite." }
if (Test-Path $exe) { Bien 'ya estaba compilado' }
else {
  & "$pc\compilar.ps1" | Out-Null
  if (-not (Test-Path $exe)) { Alto 'No se pudo compilar PanelPixel.exe. Ejecuta .\panel\pc\compilar.ps1 para ver el motivo.' }
  Bien 'compilado con el compilador de Windows'
}
$lista = "$pc\permitidas.txt"
$ips = @(if (Test-Path $lista) { Get-Content $lista | ForEach-Object { $_.Trim() } | Where-Object { $_ } })
$reabrir = $false
if ($ips -notcontains $ipTel) { $ips += $ipTel; $ips | Set-Content $lista -Encoding ascii; $reabrir = $true }
Bien "solo aceptara a: $($ips -join ', ')"

function PermisosListos {
  $r = @(Get-NetFirewallRule -DisplayName $nombre -ErrorAction SilentlyContinue)
  $t = Get-ScheduledTask -TaskName $nombre -ErrorAction SilentlyContinue
  if ($r.Count -ne 1 -or -not $t) { return $false }
  $dir = @(($r[0] | Get-NetFirewallAddressFilter).RemoteAddress)
  return ("$($r[0].Enabled)" -eq 'True' -and "$($r[0].Action)" -eq 'Allow' -and "$($r[0].Profile)" -eq 'Private' -and
    ($r[0] | Get-NetFirewallApplicationFilter).Program -eq $exe -and "$(($r[0] | Get-NetFirewallPortFilter).LocalPort)" -eq "$puerto" -and
    -not (Compare-Object $dir $ips) -and $t.Actions[0].Execute -eq $exe -and "$($t.Principal.RunLevel)" -eq 'Limited')
}
Paso 'Firewall y arranque con Windows'
if (PermisosListos) { Bien 'ya estaban listos' }
else {
  $e = $exe.Replace("'", "''"); $c = $pc.Replace("'", "''"); $yo = [Security.Principal.WindowsIdentity]::GetCurrent().Name.Replace("'", "''")
  $orden = @"
`$ErrorActionPreference = 'Stop'
Remove-NetFirewallRule -DisplayName '$nombre' -ErrorAction SilentlyContinue
New-NetFirewallRule -DisplayName '$nombre' -Direction Inbound -Action Allow -Profile Private -Protocol TCP -LocalPort $puerto -RemoteAddress '$($ips -join "','")' -Program '$e' | Out-Null
`$a = New-ScheduledTaskAction -Execute '$e' -WorkingDirectory '$c'
`$d = New-ScheduledTaskTrigger -AtLogOn -User '$yo'
`$p = New-ScheduledTaskPrincipal -UserId '$yo' -LogonType Interactive -RunLevel Limited
`$o = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([TimeSpan]::Zero)
Register-ScheduledTask -TaskName '$nombre' -Action `$a -Trigger `$d -Principal `$p -Settings `$o -Force | Out-Null
"@
  Write-Host '   Windows va a pedir permiso de administrador: presiona Si. Es para una regla del firewall y para abrir el panel al iniciar sesion.'
  try { Start-Process powershell.exe -ArgumentList "-NoProfile -EncodedCommand $([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($orden)))" -Verb RunAs -WindowStyle Hidden -Wait -ErrorAction Stop }
  catch { Alto 'No se dio el permiso de administrador. Repite y presiona Si.' }
  if (-not (PermisosListos)) { Alto 'No quedaron la regla del firewall y la tarea "Panel Pixel". Repite; si vuelve a pasar, revisa si tu antivirus maneja el firewall.' }
  Bien 'regla del firewall y tarea "Panel Pixel"'
}

function Vivo { try { return (Invoke-WebRequest "http://127.0.0.1:$puerto/vivo" -UseBasicParsing -TimeoutSec 3).Content -eq 'ok' } catch { return $false } }
Paso 'Abrir el programa'
if ($corre -and $reabrir) { $corre | Stop-Process -Force; $corre | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue; $corre = @() }
if (-not $corre) { try { Start-ScheduledTask -TaskName $nombre -ErrorAction Stop } catch { Start-Process $exe -WorkingDirectory $pc -ErrorAction SilentlyContinue } }
$t = Get-Date; while (-not (Vivo) -and ((Get-Date) - $t).TotalSeconds -lt 20) { Start-Sleep 1 }
if (-not (Vivo)) {
  if ($sac) { Alto 'El programa no abre. Lo mas probable es que lo bloquee el Control inteligente de aplicaciones. Ver PANEL.md.' }
  Alto 'El programa no abre. Mira panel\pc\panel.log y si tu antivirus lo bloqueo.'
}
$clave = "$(Get-Content "$pc\clave.txt" -ErrorAction SilentlyContinue)".Trim()
if ($clave -notmatch '^[0-9a-f]{48}$') { Alto 'panel\pc\clave.txt no tiene una clave valida. Cierra el panel, borra ese archivo y repite.' }
Bien 'funcionando; icono junto al reloj'

Paso 'App del telefono'
$quiero = if ((Get-Content "$Raiz\panel\app\AndroidManifest.xml" -Raw) -match 'versionCode="(\d+)"') { $Matches[1] }
function VersionApp { if ("$(& $adb shell dumpsys package pixel.panel)" -match 'versionCode=(\d+)') { $Matches[1] } }
if ((VersionApp) -eq $quiero) { Bien 'ya estaba instalada' }
else {
  Despertar
  Write-Host '   Si Play Protect pregunta en el telefono, elige "Instalar de todas formas". Hay unos 90 segundos.'
  $r = & $adb install -r "$Raiz\panel\app\panel.apk" 2>&1 | ForEach-Object { "$_" }
  if ((VersionApp) -ne $quiero) { Alto "No se instalo la app. $r" }
  Bien 'instalada'
}

Paso 'Vigilante del telefono'
$cambio = $false
Root "mkdir -p $D && chmod 700 $D" | Out-Null
foreach ($x in @(@('vigilar.sh', "$D/vigilar.sh", '700'), @('pixel-panel.sh', '/data/adb/service.d/pixel-panel.sh', '755'))) {
  Subir "$Raiz\panel\telefono\$($x[0])" "/data/local/tmp/$($x[0])"
  $c = 't=/data/local/tmp/@A; d=@B; if cmp -s $t $d; then rm $t; echo IGUAL; else /data/adb/magisk/busybox sh -n $t && cp $t $d.tmp && chmod @C $d.tmp && chown 0:0 $d.tmp && mv -f $d.tmp $d && rm $t && sync && echo PUESTO; fi'
  $r = "$(Root $c.Replace('@A', $x[0]).Replace('@B', $x[1]).Replace('@C', $x[2]))"
  if ($r -match 'PUESTO') { $cambio = $true } elseif ($r -notmatch 'IGUAL') { Alto "No se pudo copiar $($x[0]). $r" }
}
foreach ($x in @(@('clave', $clave), @('pc', $ipPc))) {   # van por la tuberia: la clave no aparece en pantalla ni en la lista de procesos
  if ("$(Root "cat $D/$($x[0]) 2>/dev/null")".Trim() -eq $x[1]) { continue }
  Root "umask 077; echo $($x[1]) > $D/$($x[0]).tmp && mv -f $D/$($x[0]).tmp $D/$($x[0]) && sync" | Out-Null
  if ("$(Root "cat $D/$($x[0])")".Trim() -ne $x[1]) { Alto "No se pudo guardar $D/$($x[0]) en el telefono." }
  $cambio = $true
}
if ("$(Root "[ -f $D/apagado ] && rm $D/apagado && echo QUITADO")" -match 'QUITADO') { $cambio = $true }
if ("$(Root "/data/adb/magisk/busybox timeout 5 /data/adb/magisk/busybox wget -q -O - http://${ipPc}:$puerto/vivo")".Trim() -ne 'ok') {
  Alto "El telefono no llega a esta PC ($ipPc, puerto $puerto). Deben estar en la misma red, sin Wi-Fi de invitados. Si tienes otro antivirus con firewall, permite PanelPixel.exe en la red local."
}
Bien 'el telefono llega a la PC'
if ($cambio -or "$(Root 'pgrep -f pixel-panel/vigilar.sh')" -notmatch '\d') {
  Root 'pkill -f service.d/pixel-panel.sh; pkill -f pixel-panel/vigilar.sh; am force-stop pixel.panel; setsid sh /data/adb/service.d/pixel-panel.sh </dev/null >/dev/null 2>&1' | Out-Null
  Write-Host '   El panel tarda hasta un minuto en abrirse.'
}
$t = Get-Date; $ab = $false
while (-not $ab -and ((Get-Date) - $t).TotalSeconds -lt 60) { $ab = "$(Root 'pidof pixel.panel')" -match '\d'; if (-not $ab) { Start-Sleep 3 } }
if ("$(& $adb get-state 2>$null)" -ne 'device') { Alto 'Se perdio la conexion con el telefono antes de la ultima comprobacion. El panel ya esta instalado; conectalo y repite para confirmarlo.' }
if ("$(Root 'pgrep -f pixel-panel/vigilar.sh')" -notmatch '\d') { Alto 'El vigilante no esta corriendo. Reinicia el telefono y repite.' }
if ($ab) { Bien 'panel abierto en el telefono' } else { Aviso 'El vigilante corre, pero el panel no se abrio. Con la bateria a mas de 40 grados puede esperar a que baje. Registro: /data/adb/pixel-panel/panel.log' }
Write-Host "`nPanel listo. Reserva en tu router la IP de la PC ($ipPc) y la del telefono ($ipTel); si cambian, repite este paso." -ForegroundColor Green
