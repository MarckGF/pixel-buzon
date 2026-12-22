# PASO 3. BORRA TODO EL TELEFONO. Desbloquea el gestor de arranque.
. "$PSScriptRoot\comun.ps1"
Telefono
if ((Prop 'ro.boot.flash.locked') -eq '0') { Bien 'Ya estaba desbloqueado. No hay nada que hacer; sigue con el paso 4.'; exit 0 }
Confirmar 'BORRAR' 'Esto BORRA TODO el telefono: fotos, cuentas y aplicaciones. No se puede deshacer.'
& $adb reboot bootloader
if (-not (EsperarFastboot)) { Alto 'El telefono no aparece en modo fastboot. Revisa el controlador (paso 1) o prueba otro puerto USB.' }
Fast flashing unlock
Write-Host @"

   MIRA EL TELEFONO: con los botones de volumen elige la opcion de desbloquear ("Yes" o "UNLOCK THE BOOTLOADER") y confirma con el de encendido.
   Despues elige "Start" y pulsa encendido. Arrancara borrado, como nuevo (tarda unos minutos).
   Sigue con la seccion 5 de la guia.
"@ -ForegroundColor Yellow