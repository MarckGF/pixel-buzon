#!/system/bin/sh
# Red por cable y equipos USB del hub (Magisk post-fs-data.d).
# El chip AX88179B del hub funciona bien con cdc_ncm, pero con ax88179_178a dana los datos sin avisar, y el kernel
# elige ese primero. Aqui se apaga el enlace automatico de USB y se enlaza cada equipo con el controlador correcto.
# Si el controlador viejo llego antes, se suelta: el cable queda sin red y el telefono sigue por Wi-Fi.
# Para desactivarlo: crear /data/adb/pixel-buzon/no-red-usb y reiniciar.
D=/data/adb/pixel-buzon
BB=/data/adb/magisk/busybox
B=/sys/bus/usb
LOG=$D/red-usb.log
YO=/data/adb/post-fs-data.d/pixel-red.sh
[ -e $D/no-red-usb ] && exit 0

if [ "$1" != bucle ]; then
  echo 0 > $B/drivers_autoprobe
  # Realtek RTL8153 (0bda:8153): cdc_ether lo rechaza para cederlo a r8152, que en este kernel es de 2014 y no conoce
  # las revisiones nuevas ("Unknown version"). Se le permite usarlo en su modo CDC estandar, con los ajustes genericos (0 0).
  echo "0bda 8153 2 0 0" > $B/drivers/cdc_ether/new_id
  mv -f $LOG $LOG.1 2>/dev/null
  $BB setsid $BB sh -c "while true; do $BB sh $YO bucle; sleep 2; done" </dev/null >/dev/null 2>&1 &
  exit 0
fi

log() { read -r up _ < /proc/uptime; echo "$(date '+%F %T') [$up] $*" >> $LOG; }
leer() { v=; read -r v 2>/dev/null < "$1"; }
enlazar() { echo "$1" 2>/dev/null > $B/drivers/$2/bind && log "$1 -> $2" || log "$1: $2 no lo acepto"; }

echo 0 > $B/drivers_autoprobe
log "vigilando"
omitir=" "
while true; do
  for x in $B/drivers/ax88179_178a/[0-9]*; do
    [ -e "$x" ] || continue
    echo "${x##*/}" > $B/drivers/ax88179_178a/unbind
    log "ATENCION: ${x##*/} lo tenia ax88179_178a; se solto. Sin red por cable hasta quitar la corriente al hub"
  done
  nuevo=" "
  for d in $B/devices/*; do
    n=${d##*/}
    [ -e "$d/driver" ] && continue
    # Lo que ya se intento no se repite hasta que se desconecte (el numero cambia al reconectar).
    case "$n" in *:*) leer "$B/devices/${n%%:*}/devnum" ;; *) leer "$d/devnum" ;; esac
    id="$n@$v"
    case "$omitir" in *" $id "*) nuevo="$nuevo$id "; continue ;; esac
    nuevo="$nuevo$id "
    case "$n" in
      *:*)
        leer $d/bInterfaceClass; c=$v; leer $d/bInterfaceSubClass; s=$v
        case "$c-$s" in
          09-*) enlazar "$n" hub ;;
          08-*) enlazar "$n" usb-storage ;;
          03-*) enlazar "$n" usbhid ;;
          02-0d) enlazar "$n" cdc_ncm ;;
          02-06) enlazar "$n" cdc_ether ;;
          *) log "$n clase $c-$s: se deja sin controlador" ;;
        esac ;;
      *)
        leer $d/idVendor; f=$v; leer $d/idProduct; p=$v; leer $d/bNumConfigurations
        if [ "$f:$p" = 0b95:1790 ] && [ "$v" = 1 ]; then
          log "ATENCION: $n esta en el modo propio de ASIX; no se usa. Quitar el hub y su corriente 10 segundos"
        else enlazar "$n" usb; fi ;;
    esac
  done
  omitir=$nuevo
  # Android solo usa redes llamadas eth*. El aviso "add" hace que la note aunque ya haya arrancado.
  for i in /sys/class/net/usb[0-9]*; do
    [ -e "$i/device" ] || continue
    [ -e /sys/class/net/eth0 ] && break
    ip link set "${i##*/}" down; ip link set "${i##*/}" name eth0 && { echo add > /sys/class/net/eth0/uevent; log "red por cable lista: eth0"; }
  done
  sleep 1
done
