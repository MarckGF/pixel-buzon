# PASO 6. Revision completa. Solo lee; se puede usar cuando quieras.
. "$PSScriptRoot\comun.ps1"
Telefono
if (-not (TieneRoot)) { Alto 'No hay root para Shell (Magisk > Superusuario > Shell).' }
Subir "$PSScriptRoot\comprobar-en-telefono.sh" '/data/local/tmp/comprobar.sh'
$mal = 0
foreach ($l in (Root 'sh /data/local/tmp/comprobar.sh; rm /data/local/tmp/comprobar.sh')) {
  $p = "$l".Trim() -split '\|', 3
  if ($p[0] -eq 'OK') { Bien "$($p[1]): $($p[2])" } elseif ($p[0] -eq 'AVISO') { Aviso "$($p[1]): $($p[2])" } elseif ($p[0] -eq 'MAL') { $mal++; Write-Host "   [MAL] $($p[1]): $($p[2])" -ForegroundColor Red }
}
$ip = IpTelefono
if ($ip -and (Puerto $ip)) { Bien "Red: \\$ip\buzon responde desde esta PC" } else { $mal++; Write-Host "   [MAL] Red: la carpeta no responde en '$ip'" -ForegroundColor Red }
if ($mal) { Write-Host "`n$mal problema(s). Mira la tabla de averias de la guia." -ForegroundColor Red } else { Write-Host "`nTodo correcto." -ForegroundColor Green }