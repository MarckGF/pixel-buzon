# PASO 4. Descarga el arranque original de Google, lo modifica con Magisk y lo graba. Tambien activa el encendido al recibir corriente.
# -SoloParchar: prepara la imagen y se detiene sin grabar nada.
param([switch]$SoloParchar)
. "$PSScriptRoot\comun.ps1"
Telefono
$dev = Prop 'ro.product.device'; $id = Prop 'ro.build.id'; $ser = Prop 'ro.serialno'
if ($dev -notin 'marlin','sailfish') { Alto "Modelo no admitido: $dev" }
if ((Prop 'ro.boot.flash.locked') -ne '0') { Alto 'El gestor de arranque sigue bloqueado. Haz antes el paso 3.' }
if (-not $SoloParchar -and "$(& $adb shell 'magisk -V 2>/dev/null')".Trim() -eq "$MagiskCodigo") {
  if (-not (& $adb shell pm list packages com.topjohnwu.magisk)) { & $adb install "$Desc\magisk\Magisk-v30.6.apk" }
  Bien 'Ya tiene Magisk 30.6. Sigue con la seccion 7 de la guia.'; exit 0
}

$dir = "$Desc\arranque\$dev-$id"; New-Item -ItemType Directory -Force $dir | Out-Null
Paso "Arranque original de $dev $id"
if (-not (Test-Path "$dir\boot.img")) {
  $zip = Get-ChildItem $Desc -Recurse -Filter "$dev-$($id.ToLower())-factory-*.zip" | Select-Object -First 1 -ExpandProperty FullName
  Write-Host '   Terminos de Google para estas imagenes: https://developers.google.com/android/images'
  Confirmar 'ACEPTO' 'Hay que descargar la imagen oficial (unos 1.4 GB). Aceptas los terminos de Google?'
  $pag = (curl.exe -s -L -b 'devsite_wall_acks=nexus-image-tos' 'https://developers.google.com/android/images') -join "`n"
  $m = [regex]::Match($pag, "https://dl\.google\.com/dl/android/aosp/$dev-$([regex]::Escape($id.ToLower()))-factory-[0-9a-f]+\.zip")
  if (-not $m.Success) { Alto "Google no lista una imagen para $dev $id. No sigas: el arranque debe ser EXACTAMENTE de la misma version." }
  $sum = [regex]::Match($pag.Substring($m.Index, 600), '\b[0-9a-f]{64}\b').Value
  if (-not $sum) { Alto 'No encuentro la suma SHA-256 publicada por Google.' }
  if (-not $zip) { $zip = "$dir\" + ($m.Value -split '/')[-1]; curl.exe -L -o $zip $m.Value }
  if ((Get-FileHash $zip).Hash.ToLower() -ne $sum) { Alto "La descarga esta danada o no es la de Google. Borra $zip y repite." }
  Bien 'imagen identica a la publicada por Google'
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z = [IO.Compression.ZipFile]::OpenRead($zip); $e = $z.Entries | Where-Object Name -like "image-$dev-*.zip"
  [IO.Compression.ZipFileExtensions]::ExtractToFile($e, "$dir\image.zip", $true); $z.Dispose()
  $z = [IO.Compression.ZipFile]::OpenRead("$dir\image.zip"); $e = $z.Entries | Where-Object Name -eq 'boot.img'
  [IO.Compression.ZipFileExtensions]::ExtractToFile($e, "$dir\boot.img", $true); $z.Dispose(); Remove-Item "$dir\image.zip"
}
Bien "boot.img ($((Get-Item "$dir\boot.img").Length) bytes). GUARDALO: es lo que recupera el telefono."

Paso 'Modificar el arranque con Magisk 30.6'
$apk = "$Desc\magisk\Magisk-v30.6.apk"; if (-not (Test-Path $apk)) { Alto 'Falta Magisk. Ejecuta el paso 1.' }
$w = "$Tmp\patch"; if (Test-Path $w) { Remove-Item $w -Recurse -Force }; New-Item -ItemType Directory $w | Out-Null
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($apk)
foreach ($e in $z.Entries) {
  if ($e.FullName -like 'lib/arm64-v8a/lib*.so') { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $w ($e.Name -replace '^lib' -replace '\.so$'))) }
  elseif ($e.FullName -in 'assets/boot_patch.sh','assets/util_functions.sh','assets/stub.apk') { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $w $e.Name)) }
}
$z.Dispose()
if (-not (& $adb shell pm list packages com.topjohnwu.magisk)) { & $adb install $apk | Out-Null }
& $adb shell 'rm -rf /data/local/tmp/mgr; mkdir -p /data/local/tmp/mgr'
& $adb push "$w\." /data/local/tmp/mgr/ 2>$null | Out-Null; & $adb push "$dir\boot.img" /data/local/tmp/mgr/boot.img 2>$null | Out-Null
& $adb shell 'cd /data/local/tmp/mgr && chmod 755 * && KEEPVERITY=true KEEPFORCEENCRYPT=true PATCHVBMETAFLAG=false RECOVERYMODE=false LEGACYSAR=true sh boot_patch.sh boot.img 2>&1 | grep ^-'
Remove-Item "$dir\magisk_boot.img" -ErrorAction SilentlyContinue
& $adb pull /data/local/tmp/mgr/new-boot.img "$dir\magisk_boot.img" 2>$null | Out-Null
& $adb shell 'rm -rf /data/local/tmp/mgr'; Remove-Item $w -Recurse -Force
if (-not (Test-Path "$dir\magisk_boot.img")) { Alto 'Magisk no genero la imagen. No se ha grabado nada.' }
$tam = (Get-Item "$dir\magisk_boot.img").Length
if ($tam -gt 33554432) { Alto "La imagen ocupa $tam bytes y la particion 33554432: NO CABE. No se ha grabado nada." }
Bien "imagen lista: $tam bytes de 33554432"
if ($SoloParchar) { Write-Host "`nFin de la prueba: no se ha grabado nada."; exit 0 }

Confirmar 'GRABAR' 'Se va a grabar el arranque modificado. No desconectes el cable.'
& $adb reboot bootloader
if (-not (EsperarFastboot)) { Alto 'No aparece en modo fastboot. No se ha grabado nada.' }
if ("$(Fast getvar product)" -notmatch $dev) { Aviso "fastboot dice: $(Fast getvar product)" }
Fast flash boot "$dir\magisk_boot.img"
Fast oem off-mode-charge 0
Fast reboot
Paso 'Arrancando (hasta 4 minutos)'
if (-not (EsperarAndroid)) { Alto "No arranca. Recuperacion: apagado, volumen abajo + encendido, y luego:  fastboot flash boot `"$dir\boot.img`"" }
if ("$(& $adb shell 'magisk -V')".Trim() -eq "$MagiskCodigo") { Bien 'Magisk 30.6 funcionando' } else { Alto 'Arranco, pero sin Magisk.' }
& $adb shell 'input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard; monkey -p com.topjohnwu.magisk -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1'
Write-Host "`nHe abierto la app Magisk en el telefono. Sigue con la seccion 7 de la guia." -ForegroundColor Green