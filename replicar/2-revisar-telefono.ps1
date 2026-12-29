# PASO 2. Solo mira el telefono; no cambia nada.
. "$PSScriptRoot\comun.ps1"
Telefono
$dev = Prop 'ro.product.device'; $and = Prop 'ro.build.version.release'; $id = Prop 'ro.build.id'
Paso "Modelo: $(Prop 'ro.product.model') ($dev)"
if ($dev -in 'marlin','sailfish') { Bien 'Pixel de primera generacion: ilimitado en calidad original' }
else { Alto 'No es un Pixel (2016) ni un Pixel XL (2016). Esta guia NO sirve tal cual y los demas modelos no tienen calidad original ilimitada. No sigas.' }
if ($dev -eq 'sailfish') { Aviso 'El montaje solo se ha probado en un Pixel XL (marlin). Deberia funcionar igual, pero seras el primero.' }
Paso "Android $and, compilacion $id"
if ($id -eq 'QP1A.191005.007.A3') { Bien 'es la ultima version oficial' }
elseif ($and -eq '10') { Aviso 'Es Android 10 pero no la ultima. Mejor actualiza en Configuracion > Sistema > Avanzada > Actualiz. del sistema.' }
else { Alto 'Actualiza primero a Android 10 en Configuracion > Sistema > Avanzada > Actualiz. del sistema (repite hasta que diga que esta al dia).' }
Paso 'Desbloqueo'
if ((Prop 'ro.boot.flash.locked') -eq '0') { Bien 'el bootloader ya esta desbloqueado (salta el paso 3)' }
elseif ((Prop 'sys.oem_unlock_allowed') -eq '1') { Bien 'desbloqueo OEM permitido' }
else { Alto 'Activa "Desbloqueo de OEM" en Opciones para programadores. Si sale en gris y no deja, es un modelo de operadora (Verizon) y no se puede usar.' }
Paso 'Restos de otros intentos'
$resto = @(); $mv = "$(& $adb shell 'magisk -V 2>/dev/null')".Trim()
if ($mv -match '^\d+$' -and $mv -ne "$MagiskCodigo") { $resto += "Magisk $mv (esta guia usa $MagiskCodigo)" }
if ($mv -ne "$MagiskCodigo" -and (& $adb shell pm list packages com.topjohnwu.magisk)) { $resto += 'la app Magisk de antes' }
if ($mv -ne "$MagiskCodigo" -and (& $adb shell pm list packages com.termux)) { $resto += 'Termux de antes' }
if ($resto.Count -eq 1 -and $resto[0] -like 'Magisk *') { Aviso "El arranque conserva $($resto[0]), sin mas restos. Si ya restableciste el telefono, sigue: el paso 4 lo reemplaza. Si no, mira 'Si ya lo intentaste con otra guia' en la seccion 3." }
elseif ($resto) { Aviso "Encontrado: $($resto -join ', '). Empieza de cero: mira 'Si ya lo intentaste con otra guia' en la seccion 3." } else { Bien 'nada que estorbe' }
Paso 'Bateria'
$b = [int]("$(& $adb shell dumpsys battery | Select-String '^\s*level')" -replace '\D')
if ($b -ge 50) { Bien "$b %" } else { Alto "$b %. Cargala al menos al 50 % antes de seguir." }
Write-Host "`nTelefono apto." -ForegroundColor Green