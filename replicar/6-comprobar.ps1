# PASO 6. Revision completa. No cambia nada (crea y borra un archivo de prueba en la carpeta). Se puede usar cuando quieras.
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
if ($ip -and (Puerto $ip)) { Bien "Red: \\$ip\buzon responde desde esta PC"
  $cred = Credencial $ip; $otra = -not $cred; if ($otra) { $cred = CredencialAnterior }
  if (-not $cred) { Aviso "Permisos: no encuentro el archivo credenciales de $ip; no puedo probar a escribir" }
  elseif ($otra -and (ProbarCarpeta $ip (LeerClave $cred))) { Aviso "Permisos: no hay archivo credenciales para $ip y la clave de $(Split-Path $cred -Leaf) no sirve; no puedo probar a escribir" }
  elseif ($mot = ProbarCarpeta $ip (LeerClave $cred)) { $mal++; Write-Host "   [MAL] Permisos: la carpeta $mot" -ForegroundColor Red }
  else { Bien 'Permisos: se puede entrar, escribir, leer y borrar' }
} else { $mal++; Write-Host "   [MAL] Red: la carpeta no responde en '$ip'" -ForegroundColor Red }
if ($mal) { Write-Host "`n$mal problema(s). Mira la tabla de problemas de la guia." -ForegroundColor Red } else { Write-Host "`nTodo correcto." -ForegroundColor Green }