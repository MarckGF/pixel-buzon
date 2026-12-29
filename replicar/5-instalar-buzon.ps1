# PASO 5. Instala ACC (bateria), Termux, Samba y los scripts del buzon. Se puede repetir: no borra fotos ni cambia la clave.
. "$PSScriptRoot\comun.ps1"
Telefono
Paso 'Requisitos'
if (-not (TieneRoot)) { Alto 'No hay permiso de superusuario. Abre Magisk > Superusuario y activa "Shell". Luego repite.' }
Bien 'root'
if ("$(Root '[ -x /data/adb/magisk/busybox ] && echo si')".Trim() -ne 'si') { Alto 'Falta la configuracion adicional de Magisk. Abre la app Magisk en el telefono, acepta la configuracion adicional, espera a que reinicie y repite.' }
Bien 'Magisk completo'
foreach ($f in "$Desc\acc\acc_v2023.10.16_202310160.zip","$Desc\termux\com.termux_1002.apk") { if (-not (Test-Path $f)) { Alto 'Faltan descargas. Ejecuta antes 1-preparar-pc.ps1' } }
if ("$(& $adb shell locksettings verify)" -notmatch 'verified successfully') { Alto 'El telefono tiene PIN, patron o clave. Quitalo (Configuracion > Seguridad > Bloqueo de pantalla > Ninguno): con el, el buzon no vuelve solo tras un reinicio.' }
Bien 'sin bloqueo de pantalla'
$ip = IpTelefono; if (-not $ip) { Alto 'El telefono no tiene Wi-Fi.' }
$sub = ($ip -replace '\d+$'); Bien "Wi-Fi: $ip (la carpeta aceptara equipos de $($sub)x)"

Paso 'ACC (limitador de carga)'
if ("$(Root '[ -d /data/adb/vr25/acc-data ] && echo si')".Trim() -ne 'si') {
  & $adb push "$Desc\acc\acc_v2023.10.16_202310160.zip" /data/local/tmp/acc-nuevo.zip | Out-Null
  Root 'magisk --install-module /data/local/tmp/acc-nuevo.zip | tail -3; rm /data/local/tmp/acc-nuevo.zip'
  Write-Host '   Reiniciando...'; & $adb reboot; Start-Sleep 15
  if (-not (EsperarAndroid)) { Alto 'No volvio a arrancar.' }; Start-Sleep 30
  if ("$(Root '[ -d /data/adb/vr25/acc-data ] && echo si')".Trim() -ne 'si') { Alto 'ACC no quedo instalado. Repite este paso; si vuelve a pasar, copia las lineas de arriba.' }
}
Bien 'instalado'

Paso 'Termux'
if (-not (& $adb shell pm list packages com.termux)) {
  Despertar
  Aviso 'Mira el telefono: si Play Protect pregunta, toca "Mas detalles" y "Instalar de todas formas". Hay unos 90 segundos; despues se cancela solo.'
  & $adb install "$Desc\termux\com.termux_1002.apk"
}
if (-not (& $adb shell pm list packages com.termux)) { Alto 'Termux no se instalo. Mira el telefono: si Play Protect pregunta, elige "Instalar de todas formas". Repite este paso cuando puedas mirar la pantalla.' }
if ("$(& $adb shell 'dumpsys package com.termux 2>/dev/null | grep targetSdk')" -match 'targetSdk=(\d+)' -and [int]$Matches[1] -gt 28) { Alto 'Este Termux no es el de F-Droid y Android no le deja ejecutar programas. Desinstalalo en el telefono y repite.' }
if ("$(Root '[ -x /data/data/com.termux/files/usr/bin/apt-get ] && echo si')".Trim() -ne 'si') {
  Write-Host '   Abriendo Termux por primera vez (necesita Internet)...'
  & $adb shell 'input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard; monkey -p com.termux -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1'
  foreach ($i in 1..40) { Start-Sleep 3; if ("$(Root '[ -x /data/data/com.termux/files/usr/bin/apt-get ] && echo si')".Trim() -eq 'si') { break } }
  if ("$(Root '[ -x /data/data/com.termux/files/usr/bin/apt-get ] && echo si')".Trim() -ne 'si') { Alto 'Termux no termino de prepararse. Abrelo a mano, espera a que muestre "$" y repite.' }
}
Bien 'listo'

Paso 'Clave de la carpeta'
$cred = Credencial $ip
if ($cred) { Bien "se conserva la de $(Split-Path $cred -Leaf)" }
else {
  $antes = CredencialAnterior
  if ($antes) { $nueva = LeerClave $antes }
  else {
    $abc = 'abcdefghijkmnpqrstuvwxyz23456789'; $b = New-Object byte[] 12; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
    $nueva = -join ($b | ForEach-Object { $abc[$_ % 32] })
  }
  $cred = "$Raiz\credenciales-buzon-$ip.txt"
  "Carpeta: \\$ip\buzon`r`nUsuario: pixel`r`nClave:   $nueva" | Set-Content -Encoding utf8 $cred
  $nueva = $null
  if ($antes) { Bien "cambio la IP; se conserva la clave de $(Split-Path $antes -Leaf), anotada en $(Split-Path $cred -Leaf)" } else { Bien "nueva, guardada en $(Split-Path $cred -Leaf)" }
}
$clave = LeerClave $cred

Paso 'Samba y scripts (la primera vez tarda unos minutos)'
& $adb shell 'rm -rf /data/local/tmp/buzon; mkdir -p /data/local/tmp/buzon'
foreach ($f in 'smb.conf','mover.sh','limpiar.sh','pixel-buzon.sh','bajar-a-70.sh') { Subir "$Raiz\telefono\$f" "/data/local/tmp/buzon/$f" }
Subir "$PSScriptRoot\instalar-en-telefono.sh" '/data/local/tmp/buzon/instalar.sh'
[IO.File]::WriteAllText("$Tmp\.p", $clave); & $adb push "$Tmp\.p" /data/local/tmp/buzon/.p | Out-Null; Remove-Item "$Tmp\.p"; $clave = $null
$sal = Root "sh /data/local/tmp/buzon/instalar.sh $sub; rm -rf /data/local/tmp/buzon"; $sal
if ("$sal" -notmatch 'INSTALACION_COMPLETA') { Alto 'Algo fallo; el motivo esta en las lineas de arriba. Se puede repetir este paso.' }

Paso 'Reinicio para comprobar que todo vuelve solo (no toques el telefono)'
& $adb reboot; Start-Sleep 15; $ok = $false
foreach ($i in 1..60) { if (Puerto $ip) { $ok = $true; break }; Start-Sleep 2 }
if (-not $ok) { Alto "La carpeta no responde en $ip. Ejecuta 6-comprobar.ps1 para ver que falta." }
Start-Sleep 5; $mot = ProbarCarpeta $ip (LeerClave $cred)
if ($mot) { Alto "La carpeta responde, pero $mot. Mira 'La carpeta dice que no tienes permiso' en la seccion 12." }
Bien 'se puede entrar, escribir, leer y borrar'
Bien "carpeta disponible: \\$ip\buzon  (usuario pixel; la clave esta en $(Split-Path $cred -Leaf))"
Write-Host "`nSigue con la seccion 9 de la guia." -ForegroundColor Green