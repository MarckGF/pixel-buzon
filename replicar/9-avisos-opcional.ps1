# PASO 9 (OPCIONAL). Avisos por Telegram cuando algo falla. Leer antes AVISOS.md.
#   9-avisos-opcional.ps1                 instala los avisos. La primera vez pide la clave de tu bot, sin mostrarla.
#   9-avisos-opcional.ps1 -CambiarClave   pide otra clave y reemplaza la anterior solo si funciona.
#   9-avisos-opcional.ps1 -Servidor 192.168.1.10 -Nombre casa -Puerto 80    vigila tambien un servidor de tu red (opcional).
# No toca el buzon ni las fotos. La clave queda solo en el telefono: no se guarda en esta PC.
param([switch]$CambiarClave, [string]$Servidor, [string]$Nombre, [int]$Puerto)
. "$PSScriptRoot\comun.ps1"
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$D = '/data/adb/pixel-buzon'

# La clave viaja por la tuberia hacia busybox, cuyo printf es interno: no aparece en pantalla ni en la lista de procesos.
# La primera linea va vacia: si algo se antepone a lo enviado, no se pierde ninguna orden.
function RootBB([string]$s) { ("`n" + $s.Replace("`r", "") + "`n#") | & $adb shell "su -c '/data/adb/magisk/busybox sh'" }

Telefono
Paso 'Requisitos'
if (-not (TieneRoot)) { Alto 'No hay permiso de superusuario. Abre Magisk > Superusuario y activa "Shell". Luego repite.' }
if ("$(Root "grep -c incompletos $D/mover.sh 2>/dev/null")".Trim() -notmatch '^[1-9]') { Alto 'El buzon no esta instalado o es de una version anterior. Ejecuta antes 5-instalar-buzon.ps1' }
if ("$(Root '[ -x /system/bin/curl ] && echo si')".Trim() -ne 'si') { Alto 'Este Android no trae curl y sin el no se pueden enviar avisos.' }
if ($Servidor -and $Servidor -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { Alto '-Servidor debe ser una IP, por ejemplo 192.168.1.10' }
if ($Nombre -and $Nombre -notmatch '^[A-Za-z0-9 ._-]{1,30}$') { Alto '-Nombre solo admite letras sin acento, numeros, espacios, punto y guion.' }
Bien 'buzon instalado'

$nuevo = $CambiarClave -or "$(Root "[ -s $D/telegram.conf ] && echo si")".Trim() -ne 'si'
if (-not $nuevo) { Paso 'Clave del bot'; Bien 'ya estaba guardada en el telefono; se conserva' }
else {
  Paso 'Clave del bot'
  $sec = Read-Host '   Pega la clave que te dio @BotFather y presiona Enter (no se vera)' -AsSecureString
  $k = (New-Object Net.NetworkCredential('', $sec)).Password.Trim()
  if ($k -notmatch '^\d{8,}:[A-Za-z0-9_-]{30,}$') { Alto 'Eso no parece una clave de bot. No se cambio nada.' }
  function Telegram($que) {   # sin mostrar la direccion si falla, porque lleva la clave
    try { return Invoke-RestMethod "https://api.telegram.org/bot$k/$que" -TimeoutSec 20 -ErrorAction Stop }
    catch { $n = 0; try { $n = [int]$_.Exception.Response.StatusCode } catch {}; return [pscustomobject]@{ ok = $false; codigo = $n } }
  }
  $yo = Telegram 'getMe'
  if (-not $yo.ok) { if ($yo.codigo -in 401, 404) { Alto 'Telegram no acepta esa clave. Copiala otra vez de @BotFather. No se cambio nada.' } else { Alto 'Esta PC no pudo llegar a Telegram. Revisa Internet y repite. No se cambio nada.' } }
  Bien "bot @$($yo.result.username)"

  Paso 'Tu chat'
  $cod = "$(Get-Random -Minimum 100000 -Maximum 999999)"
  Write-Host "   En Telegram, abre @$($yo.result.username), presiona Iniciar y enviale este numero: $cod" -ForegroundColor Yellow
  $chat = $null; $desde = 0; $t = Get-Date
  while (-not $chat -and ((Get-Date) - $t).TotalSeconds -lt 300) {
    $r = Telegram "getUpdates?timeout=10&offset=$desde"
    if (-not $r.ok) { if ($r.codigo -eq 409) { Alto 'Otro programa ya usa ese bot. Crea uno nuevo solo para el Pixel.' }; Start-Sleep 3; continue }
    foreach ($u in $r.result) { $desde = $u.update_id + 1; if ("$($u.message.text)".Trim() -eq $cod) { $chat = "$($u.message.chat.id)" } }
  }
  if (-not $chat) { Alto 'No llego el numero en 5 minutos. Repite este paso. No se cambio nada.' }
  if ($chat -notmatch '^-?\d+$') { Alto 'Telegram dio un chat inesperado. No se cambio nada.' }
  Bien 'chat reconocido'

  Paso 'Prueba desde el telefono'
  $orden = @'
umask 077; F=/data/adb/pixel-buzon/telegram.conf
printf 'TOKEN=%s\nCHAT=%s\n' '@CLAVE@' '@CHAT@' > $F.nuevo; chmod 600 $F.nuevo
r=$(printf 'url = "https://api.telegram.org/bot%s/sendMessage"\n' '@CLAVE@' | /system/bin/curl -s -m 30 -K - -d "chat_id=@CHAT@" --data-urlencode "text=El Pixel ya puede avisarte por aqui.")
case "$r" in *'"ok":true'*) mv -f $F.nuevo $F && sync && echo GUARDADA ;; *) rm -f $F.nuevo; echo RECHAZADA ;; esac
'@
  $r = "$(RootBB $orden.Replace('@CLAVE@', $k).Replace('@CHAT@', $chat))"; $k = $null; $orden = $null
  if ($r -notmatch 'GUARDADA') { Alto 'El telefono no pudo enviar el mensaje. Revisa que tenga Internet y repite. Se conserva lo que habia.' }
  Bien 'mensaje enviado; debe haberte llegado'
}

if ($Servidor) {
  Paso 'Servidor de tu red'
  $p = if ($Puerto) { "$Puerto" } else { '' }
  $r = RootBB "N=`$(sed -n 4p $D/servidor.ip 2>/dev/null); printf '%s\n%s\n%s\n%s\n' '$Servidor' '$Nombre' '$p' `"`$N`" > $D/servidor.tmp && mv -f $D/servidor.tmp $D/servidor.ip && sync && head -n 1 $D/servidor.ip"
  if ("$r".Trim() -ne $Servidor) { Alto 'No se pudo guardar la IP del servidor.' }
  Bien "se vigilara $Servidor"
}

Paso 'Avisos en el telefono'
$cambio = $false
foreach ($x in @(@('avisos.sh', "$D/avisos.sh"), @('pixel-avisos.sh', '/data/adb/service.d/pixel-avisos.sh'))) {
  Subir "$Raiz\telefono\$($x[0])" "/data/local/tmp/$($x[0])"
  $c = 't=/data/local/tmp/@A; d=@B; if cmp -s $t $d; then rm $t; echo IGUAL; else /data/adb/magisk/busybox sh -n $t && cp $t $d.tmp && chmod 755 $d.tmp && chown 0:0 $d.tmp && mv -f $d.tmp $d && rm $t && sync && echo PUESTO; fi'
  $r = "$(Root $c.Replace('@A', $x[0]).Replace('@B', $x[1]))"
  if ($r -match 'PUESTO') { $cambio = $true } elseif ($r -notmatch 'IGUAL') { Alto "No se pudo copiar $($x[0]). $r" }
}
if ($cambio -or $nuevo -or $Servidor -or "$(Root "pgrep -f $D/avisos.sh")" -notmatch '\d') {
  Root "pkill -f service.d/pixel-avisos.sh; pkill -f $D/avisos.sh; /data/adb/magisk/busybox setsid sh /data/adb/service.d/pixel-avisos.sh </dev/null >/dev/null 2>&1" | Out-Null
  Start-Sleep 3
}
if ("$(Root "pgrep -f $D/avisos.sh")" -notmatch '\d') { Alto 'Los avisos no estan corriendo. Reinicia el telefono y repite.' }
Bien 'corriendo; arrancan solos con el telefono'
if ("$(Root "[ -e $D/no-avisos ] && echo si")".Trim() -eq 'si') { Aviso 'Estan callados a mano. Para activarlos, borra /data/adb/pixel-buzon/no-avisos (ver AVISOS.md).' }
if ($nuevo) {
  if ("$(Root "/data/adb/magisk/busybox sh $D/avisos.sh resumen && echo ENVIADO")" -match 'ENVIADO') { Bien 'resumen de prueba enviado' } else { Aviso 'No salio el resumen de prueba. Mira /data/adb/pixel-buzon/avisos.log' }
}
Write-Host "`nAvisos listos. Cada dia a las 21:00 llega un resumen: si un dia no llega, revisa el telefono." -ForegroundColor Green
