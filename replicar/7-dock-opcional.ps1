# PASO 7 (OPCIONAL). Hub USB-C con red por cable y disco externo. Leer antes DOCK.md.
#   7-dock-opcional.ps1 -Red      instala la proteccion de la red por cable. No borra nada.
#   7-dock-opcional.ps1 -Disco    prepara el disco del hub. Si hay que formatearlo, pide escribir FORMATEAR.
param([switch]$Red, [switch]$Disco)
. "$PSScriptRoot\comun.ps1"
if (-not ($Red -or $Disco)) { Alto 'Indica -Red o -Disco. Lee antes DOCK.md.' }
Telefono
Paso 'Requisitos'
if (-not (TieneRoot)) { Alto 'No hay permiso de superusuario. Abre Magisk > Superusuario y activa "Shell". Luego repite.' }
if ("$(Root 'grep -c "^con_disco()" /data/adb/pixel-buzon/mover.sh 2>/dev/null')".Trim() -ne '1') { Alto 'El buzon no esta instalado o es de una version anterior. Ejecuta antes 5-instalar-buzon.ps1' }
Bien 'buzon instalado'

function Poner($nombre, $destino) {   # copia, revisa y sustituye de una vez
  Subir "$Raiz\telefono\$nombre" "/data/local/tmp/$nombre"
  $c = 't=/data/local/tmp/@A; d=@B; mkdir -p ${d%/*}; /data/adb/magisk/busybox sh -n $t && cp $t $d.tmp && chmod 755 $d.tmp && chown 0:0 $d.tmp && mv -f $d.tmp $d && rm $t && sync && echo PUESTO'
  $r = Root $c.Replace('@A', $nombre).Replace('@B', $destino)
  if ("$r" -notmatch 'PUESTO') { Alto "No se pudo copiar $nombre. $r" }
  Bien "$nombre instalado"
}

if ($Red) {
  Paso 'Red por cable'
  Poner 'pixel-red.sh' '/data/adb/post-fs-data.d/pixel-red.sh'
  Aviso 'Empieza a proteger despues de reiniciar. No conectes el cable de red antes.'
}

if ($Disco) {
  Paso 'Disco externo'
  # Solo lo que cuelga de un puerto USB: sda a sdf son la memoria interna del telefono. Los discos con particiones no se ofrecen enteros.
  $ver = @'
for v in $(sm list-volumes public | grep ' mounted' | cut -d' ' -f1); do sm unmount $v; done
for b in /sys/class/block/sd*; do
  case "$(readlink -f $b)" in */usb[0-9]*/*) ;; *) continue ;; esac
  n=${b##*/}; ls -d $b/$n[0-9]* >/dev/null 2>&1 && continue
  i=$(blkid /dev/block/$n); m=$(cat /sys/class/block/$(echo $n | tr -d 0-9)/device/model)
  echo "DISCO|$n|$(cat $b/size)|$m|$(echo "$i" | sed -n 's/.* TYPE="\([^"]*\)".*/\1/p')|$(echo "$i" | sed -n 's/.*LABEL="\([^"]*\)".*/\1/p')"
done
'@
  $l = @(Root $ver | Where-Object { $_ -match '^DISCO\|' })
  if ($l.Count -eq 0) { Alto 'No veo ningun disco USB. Revisa que el hub tenga corriente y que el disco este en un puerto de datos.' }
  if ($l.Count -gt 1) { $l; Alto 'Hay mas de un disco o particion USB. Deja un solo disco, con una sola particion. Los discos preparados en Windows suelen traer otra oculta: mira "Una sola particion" en DOCK.md.' }
  $x = $l[0].Trim().Split('|'); $n = $x[1]; $gb = [math]::Round([double]$x[2] * 512 / 1e9)
  if ($n -notmatch '^sd[a-z]+\d*$') { Alto "Nombre inesperado: $n" }
  Bien "$n, $gb GB, $($x[3].Trim())"
  $ya = "$(Root 'cat /data/adb/pixel-buzon/disco.uuid 2>/dev/null')".Trim()
  if (-not $ya -and "$(Root 'head -n 1 /data/adb/pixel-buzon/nube.txt')" -notmatch 'todo respaldado|: 0 de 0') { Alto 'Todavia hay fotos sin subir. El disco tapa las que estan en el telefono: espera a que ESTADO.txt diga "todo respaldado".' }
  if ($x[4] -eq 'ext4' -and $x[5] -eq 'BUZON') { Bien 'ya estaba preparado; no se formatea' }
  else {
    Confirmar 'FORMATEAR' "Se BORRARA TODO lo que hay en este disco: $($x[3].Trim()), $gb GB, formato actual '$($x[4])'."
    # mke2fs del telefono: uno mas moderno puede crear un ext4 que este kernel no abre
    $c = 'case "$(readlink -f /sys/class/block/@N)" in */usb[0-9]*/*) mke2fs -F -q -t ext4 -L BUZON -m 0 -O ^metadata_csum,^64bit /dev/block/@N </dev/null 2>&1 && sync && echo FORMATEADO ;; *) echo no es USB ;; esac'
    $r = Root $c.Replace('@N', $n)
    if ("$r" -notmatch 'FORMATEADO') { Alto "No se pudo formatear. $r" }
    Bien 'formateado'
  }
  $u = if ("$(Root "blkid /dev/block/$n")" -match ' UUID="([0-9a-f-]{36})"') { $Matches[1] }
  if (-not $u) { Alto 'No se pudo leer el identificador del disco.' }
  Poner 'disco.sh' '/data/adb/pixel-buzon/disco.sh'
  $r = Root "echo $u > /data/adb/pixel-buzon/disco.uuid && rm -f /data/adb/pixel-buzon/sin-disco && sync && cat /data/adb/pixel-buzon/disco.uuid"
  if ("$r".Trim() -ne $u) { Alto 'No se pudo guardar el identificador del disco.' }
  Bien 'disco anotado; se usara despues de reiniciar'
}
Write-Host "`nReinicia el telefono y comprueba lo que indica DOCK.md." -ForegroundColor Green
