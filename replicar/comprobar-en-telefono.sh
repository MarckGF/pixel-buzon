#!/system/bin/sh
# Revision de solo lectura. Cada linea: ESTADO|que|detalle
ok() { echo "OK|$1|$2"; }
mal() { echo "MAL|$1|$2"; }
avi() { echo "AVISO|$1|$2"; }
H=/data/data/com.termux; P=$H/files/usr; D=/data/adb/pixel-buzon; S=/sys/class/power_supply
T=$(stat -c %u $H 2>/dev/null)

[ "$(magisk -V)" = 30600 ] && ok Magisk 30.6 || mal Magisk "version $(magisk -V); la probada es 30600"
[ "$(getenforce)" = Enforcing ] && ok SELinux activo || avi SELinux "$(getenforce)"
locksettings verify 2>/dev/null | grep -q 'verified successfully' && ok Bloqueo "sin PIN" || mal Bloqueo "tiene PIN: el buzon no volvera solo tras un reinicio"

pgrep -f accd.sh >/dev/null && ok ACC corriendo || mal ACC "no esta corriendo"
C=/data/adb/vr25/acc-data/config.txt
grep -q '^dischargePolarity=[+-]' $C 2>/dev/null && ok "ACC polaridad" "$(grep '^dischargePolarity=' $C)" || mal "ACC polaridad" "vacia: ACC no limita nada"
ok Bateria "$(cat $S/bms/capacity) % real, $(($(cat $S/battery/temp) / 10)) C"
[ "$(cat $S/bms/capacity)" -le 73 ] || { pgrep -f bajar-a-70.sh >/dev/null && avi "Bateria >73 %" "bajando a 70; es normal las primeras horas" || mal "Bateria >73 %" "y nadie la esta bajando"; }

pgrep -f pixel-buzon/mover.sh >/dev/null && ok Mover corriendo || mal Mover "parado"
SP=$(pidof smbd)
if [ -n "$SP" ]; then
  X=$(cat /proc/$SP/attr/current | tr -d '\0'); case "$X" in u:r:untrusted_app*) ok Samba "corriendo como app normal" ;; *) avi Samba "contexto $X" ;; esac
else mal Samba parado; fi
iptables -t nat -S PREROUTING | grep -q 'dport 445 .*4445' && ok Redireccion "445 a 4445" || mal Redireccion "falta"
N=$(ls -ZR $H/files 2>/dev/null | grep -c 'app_data_file:s0 '); [ "$N" = 0 ] && ok Etiquetas correctas || avi Etiquetas "$N archivos de Termux mal etiquetados (repite el paso 5)"
dumpsys deviceidle whitelist | grep -q com.termux && ok "Ahorro de energia" "Termux exento" || mal "Ahorro de energia" "Termux no esta exento: la red se cortara"
for I in eth0 wlan0; do SR=$(ip -4 addr show $I 2>/dev/null | grep -oE 'inet [0-9]+\.[0-9]+\.[0-9]+\.' | cut -c6-); [ -n "$SR" ] && break; done
[ -n "$SR" ] && grep -E '^ *hosts allow' $P/etc/samba/smb.conf | grep -qF "$SR" && ok Subred "coincide con la red actual ($I)" || mal Subred "smb.conf no acepta la red actual (repite el paso 5)"

if [ -f /data/adb/post-fs-data.d/pixel-red.sh ] && [ ! -e $D/no-red-usb ]; then   # solo con hub: el chip AX88179 dana datos con su controlador viejo
  X=$(readlink /sys/class/net/eth0/device/driver)
  if [ "$(cat /sys/bus/usb/drivers_autoprobe)" != 0 ] || ! pgrep -f 'pixel-red.sh bucle' >/dev/null; then mal "Red por cable" "la proteccion no esta activa: quita el cable de red del hub"
  else case "$X" in
    */cdc_ncm|*/cdc_ether) ok "Red por cable" "con el controlador correcto (${X##*/})" ;;
    */ax88179_178a) mal "Red por cable" "con ax88179_178a, que dana los datos: quita el cable de red" ;;
    *) avi "Red por cable" "no hay hub o su chip no esta disponible (ver red-usb.log)" ;;
  esac; fi
fi

[ "$(dumpsys package com.termux | grep -cE '(READ|WRITE)_EXTERNAL_STORAGE: granted=true')" -ge 2 ] && ok Almacenamiento "Termux puede leer y escribir" || mal Almacenamiento "Termux no tiene permiso (repite el paso 5)"

F=/data/data/com.google.android.apps.photos/shared_prefs/photos.backup.backup_prefs.xml
if grep -q 'backup_prefs_account_id" value="[0-9]' $F 2>/dev/null; then
  ok "Google Fotos" "copia de seguridad activada"
  grep -q 'backup_prefs_storage_policy" value="0"' $F && ok "Calidad" original || avi "Calidad" "no parece original: revisala en la app"
else mal "Google Fotos" "la copia de seguridad no esta activada"; fi

if ! dumpsys deviceidle whitelist | grep -q com.google.android.apps.photos; then mal "Subida en segundo plano" "Android puede detenerla (repite el paso 5)"
elif dumpsys jobscheduler 2>/dev/null | tr -d '\n' | grep -q ' allowed_time_per_period_ms=86400000.*max_job_count_active=1000000'; then ok "Subida en segundo plano" "sin limite de Android"
else mal "Subida en segundo plano" "Google cambio el ajuste, pasa al activar la copia o tras reiniciar; el buzon lo repone solo: espera 10 minutos y repite esta revision. Si sigue igual, repite el paso 5"; fi
if [ -s $D/disco.uuid ]; then   # solo con disco externo
  if [ -e $D/sin-disco ]; then avi "Disco externo" "retirado a mano (borra sin-disco para volver a usarlo)"
  elif [ -e /dev/pixel-disco.ok ] && grep -q ' /mnt/pixel-disco ext4 rw,' /proc/mounts; then ok "Disco externo" "$(df -h /mnt/pixel-disco | tail -1 | awk '{print $4 " libres de " $2}')"
  else mal "Disco externo" "no disponible: lo que llegue espera sin respaldarse (conexion del hub, registro)"; fi
fi
G=$(($(stat -f -c %a /storage/emulated/0/DCIM/Camera) / 262144)); [ $G -ge 10 ] && ok "Espacio libre" "$G GB" || mal "Espacio libre" "$G GB"
if [ ! -f $D/limpiar.sh ] || [ ! -x $P/bin/sqlite3 ]; then mal "Borrado automatico" "no esta instalado (repite el paso 5)"
elif [ -e $D/no-limpiar ]; then avi "Borrado automatico" "desactivado a mano"
elif [ ! -f $D/limpieza.ultima ]; then avi "Borrado automatico" "todavia no hizo su primera revision (tarda unos 6 minutos)"
else
  R=$(cat $D/limpieza.ultima); E=$(($(date +%s) - $(stat -c %Y $D/limpieza.ultima)))
  case "$R" in
    *ERROR:*) mal "Borrado automatico" "$R" ;;
    *) [ $E -lt 10800 ] && ok "Borrado automatico" "$R" || mal "Borrado automatico" "sin revisar desde $R" ;;
  esac
fi
[ -f $D/mover.log ] && ok "Ultimo registro" "$(tail -1 $D/mover.log)" || avi Registro "todavia vacio"
