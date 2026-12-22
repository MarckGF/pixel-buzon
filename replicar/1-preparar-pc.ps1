# PASO 1. Descarga y comprueba las herramientas. No toca el telefono. Se puede repetir sin problema.
. "$PSScriptRoot\comun.ps1"
$cosas = @(
  @{ n='Android platform-tools 37.0.3 (adb y fastboot)'; f="$Desc\platform-tools_r37.0.3-win.zip"; u='https://dl.google.com/android/repository/platform-tools_r37.0.3-win.zip'; h='89d108360a3bf2924d3bea837239edaccc22fd6ff5befd3787c4348a9fe4f09d'; si={ Test-Path $fb } }
  @{ n='Controlador USB de Google r13'; f="$Desc\usb_driver\usb_driver.zip"; u='https://dl.google.com/android/repository/usb_driver_r13-windows.zip'; h='360b01d3dfb6c41621a3a64ae570dfac2c9a40cca1b5a1f136ae90d02f5e9e0b' }
  @{ n='Magisk 30.6'; f="$Desc\magisk\Magisk-v30.6.apk"; u='https://github.com/topjohnwu/Magisk/releases/download/v30.6/Magisk-v30.6.apk'; h='f1ffc3c9a5614c251ba6bada308163acc3c3d844cf01d33f55a8bc151adc34ce' }
  @{ n='ACC 2023.10.16'; f="$Desc\acc\acc_v2023.10.16_202310160.zip"; u='https://github.com/VR-25/acc/releases/download/v2023.10.16/acc_v2023.10.16_202310160.zip'; h='fe071f77a6300f1c14aee1ffc8e22452e448635a7a40e6d97480f3b44fb8c795' }
  @{ n='Termux 1002 (F-Droid)'; f="$Desc\termux\com.termux_1002.apk"; u='https://f-droid.org/repo/com.termux_1002.apk'; h='e6265a57eb5ca363808488e3b01955958bed93bc0c8a0d281849b363b11027ec' }
)
foreach ($c in $cosas) {
  Paso $c.n
  if ($c.si -and (& $c.si)) { Bien 'ya estaba'; continue }
  if (-not (Test-Path $c.f)) {
    New-Item -ItemType Directory -Force (Split-Path $c.f) | Out-Null
    try { Invoke-WebRequest $c.u -OutFile $c.f -UseBasicParsing -ErrorAction Stop } catch { Alto "No se pudo descargar: $($_.Exception.Message)" }
  }
  if ($c.h -and (Get-FileHash $c.f).Hash.ToLower() -ne $c.h) { Alto "$($c.f) no es el archivo esperado (la suma SHA-256 no coincide). Borralo y repite; si vuelve a fallar, no sigas." }
  Bien 'descargado y comprobado'
}
if (-not (Test-Path $fb)) {
  Expand-Archive "$Desc\platform-tools_r37.0.3-win.zip" "$Raiz\herramientas" -Force
  if ((Get-AuthenticodeSignature $adb).SignerCertificate.Subject -notmatch 'Google') { Aviso 'adb.exe no lleva firma de Google' }
}
Paso 'Controlador USB en Windows'
if (pnputil /enum-drivers | Select-String 'android_winusb.inf') { Bien 'ya instalado' }
else {
  Expand-Archive "$Desc\usb_driver\usb_driver.zip" "$Desc\usb_driver" -Force
  Write-Host '   Windows va a pedir permiso de administrador: presiona Si.'
  $p = Start-Process pnputil.exe -ArgumentList "/add-driver `"$Desc\usb_driver\usb_driver\android_winusb.inf`" /install" -Verb RunAs -Wait -PassThru
  if (pnputil /enum-drivers | Select-String 'android_winusb.inf') { Bien 'instalado' } else { Alto "No se instalo (codigo $($p.ExitCode))" }
}
& $adb version | Select-Object -Skip 1 -First 1
Write-Host "`nPC lista. Sigue con la seccion 3 de la guia." -ForegroundColor Green