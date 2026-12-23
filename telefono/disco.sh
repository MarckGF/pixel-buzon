#!/data/adb/magisk/busybox sh
# Monta el disco externo y lo pone en lugar de Buzon y de DCIM/Camera, para que Google Fotos lo vea como memoria interna.
# Solo actua sobre el disco cuyo UUID este en disco.uuid. Si el disco falta o falla, retira todo y borra disco.ok:
# mover.sh y limpiar.sh se detienen, y lo que llegue espera en la memoria interna hasta que el disco vuelva.
# Para retirar el disco con seguridad: crear /data/adb/pixel-buzon/sin-disco y esperar unos 10 segundos.
D=/data/adb/pixel-buzon
OK=/dev/pixel-disco.ok
M=/mnt/pixel-disco
V=/mnt/runtime/write/emulated/0      # lo que se monta aqui aparece en todas las aplicaciones
LOG=$D/mover.log
[ -s $D/disco.uuid ] || exit 0
read -r UUID < $D/disco.uuid

log() { echo "$(date '+%F %T') DISCO: $*" >> $LOG; }
montado() { grep -q " $1 " /proc/mounts; }

retirar() {
  rm -f $OK; blk=
  # Sin nada montado no se toca Samba: mientras falta el disco se pasa por aqui cada 5 s, y cerrarlo cortaria las copias.
  montado $M || montado $V/Buzon || montado $V/DCIM/Camera || return
  pkill smbd 2>/dev/null                 # mover.sh lo vuelve a abrir; asi nadie escribe en un disco que ya no esta
  sync
  for p in $V/DCIM/Camera $V/Buzon $M; do
    while montado $p; do umount $p 2>/dev/null || umount -l $p || break; done
  done
}

poner() {
  blk=$(blkid | grep "UUID=\"$UUID\"" | cut -d: -f1 | head -n 1)
  [ -n "$blk" ] && [ -b "$blk" ] || { blk=; return 1; }
  e2fsck -p "$blk" >/dev/null 2>&1; r=$?
  [ $r -lt 4 ] || { falla="e2fsck encontro errores que no puede corregir solo (codigo $r)"; return 1; }
  mkdir -p $M $V/Buzon $V/DCIM/Camera
  mount -t ext4 -o rw,nosuid,nodev,noexec,noatime,stripe=0,errors=remount-ro "$blk" $M || { falla="no se pudo montar"; return 1; }
  for c in Buzon Camera; do
    [ -d $M/$c ] || mkdir $M/$c || { falla="no se puede escribir"; return 1; }
    chown 1023:1023 $M/$c; chmod 775 $M/$c; chcon u:object_r:media_rw_data_file:s0 $M/$c
  done
  o=nosuid,nodev,noexec,noatime,fsuid=1023,fsgid=1023,gid=9997,mask=7
  mount -t sdcardfs -o $o $M/Buzon $V/Buzon && mount -t sdcardfs -o $o $M/Camera $V/DCIM/Camera || { falla="no se pudo mostrar a las aplicaciones"; return 1; }
  pkill smbd 2>/dev/null
  echo "$blk" > $OK
  am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///storage/emulated/0/DCIM/Camera >/dev/null 2>&1 </dev/null &   # recien arrancado, Android tarda en contestar
}

# Sigue ahi, montado para escritura y a la vista de las aplicaciones?
sano() {
  [ -n "$blk" ] && [ -e "/sys/class/block/${blk##*/}" ] && grep -q "^$blk $M ext4 rw," /proc/mounts &&
    montado $V/Buzon && montado $V/DCIM/Camera
}

retirar; anterior=; falla=
while true; do
  if [ -e $D/sin-disco ]; then
    [ -e $OK ] && { retirar; log "retirado; ya se puede desconectar"; anterior=retirado; }
  elif [ -e $OK ]; then
    sano || { retirar; log "ATENCION: se desconecto o fallo; lo que llegue espera en la memoria interna"; anterior=falta; }
  else
    falla=
    if poner; then log "listo en $blk"; anterior=listo
    else
      retirar
      [ "$anterior" = "falta$falla" ] || log "ATENCION: no disponible${falla:+: $falla}"
      anterior="falta$falla"
    fi
  fi
  sleep 5
done
