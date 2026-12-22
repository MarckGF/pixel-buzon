#!/data/adb/magisk/busybox sh
# Pasa a la camara los archivos del buzon que ya terminaron de copiarse.
# Se ejecuta con el busybox de Magisk: el sh de Android calcula con 32 bits y falla por encima de 2 GB.
# Las variables se pueden cambiar desde fuera para probarlo sin tocar la camara.
SRC=${SRC:-/storage/emulated/0/Buzon}
DST=${DST:-/storage/emulated/0/DCIM/Camera}
BASE=${BASE:-/data/adb/pixel-buzon}
QUIET=${QUIET:-60}          # segundos sin cambios antes de mover
EXTRA=${EXTRA:-}            # extension adicional, solo para pruebas
ONCE=${ONCE:-}              # 1 = una sola pasada y sin tocar Samba ni iptables
LOG=$BASE/mover.log
WARNED=$BASE/avisados
P=/data/data/com.termux/files/usr
NL='
'
mkdir -p "$SRC" "$DST" "$BASE"
touch "$WARNED"

log() {
  [ "$(stat -c %s "$LOG" 2>/dev/null || echo 0)" -lt 1048576 ] || mv -f "$LOG" "$LOG.1"
  echo "$(date '+%F %T') $*" >> "$LOG"
}

start_smbd() {
  T=$(stat -c %u /data/data/com.termux)
  # Contexto SELinux de app normal en vez del de Magisk. Si no se puede cambiar, arranca igualmente.
  C=u:r:untrusted_app_27:$(/system/bin/ls -Zd /data/data/com.termux | sed 's/ .*//; s/.*:s0/s0/')
  su $T -g $T -G 3003 -G 1015 -G 1023 -G 9997 -c "echo -n $C > /proc/self/attr/current; export PATH=$P/bin TMPDIR=$P/tmp HOME=/data/data/com.termux/files/home; $P/bin/smbd -D -s $P/etc/samba/smb.conf"
}

# Lo tiene abierto algun proceso de Termux? (los hijos de smbd cambian de nombre: pidof no los ve)
is_open() {
  for p in $(pgrep -u "$(stat -c %u /data/data/com.termux)"); do
    for l in /proc/$p/fd/*; do
      case "$(readlink "$l" 2>/dev/null)" in */"${SRC##*/}/$1") return 0 ;; esac
    done
  done
  return 1
}

# Windows reserva el tamano final desde el principio: una copia cortada tiene huecos.
has_holes() {
  set -- $(stat -c '%b %s' "$1")
  [ $(($1 * 512)) -lt "$2" ]
}

# MP4/MOV: recorre los bloques de primer nivel. Falla si alguno pasa del final o si falta el indice (moov).
video_ok() {
  size=$(stat -c %s "$1"); off=0; moov=; i=0
  while [ $((off + 8)) -le "$size" ] && [ $i -lt 500 ]; do
    i=$((i + 1))
    h=$(dd if="$1" bs=1 skip=$off count=16 2>/dev/null | od -An -v -tx1 | tr -d ' \n')
    len=$((0x$(echo "$h" | cut -c1-8))); type=$(echo "$h" | cut -c9-16)
    [ "$type" = 6d6f6f76 ] && moov=1
    [ $len -eq 0 ] && { off=$size; break; }
    [ $len -eq 1 ] && len=$((0x$(echo "$h" | cut -c17-32)))
    [ $len -ge 8 ] || break
    off=$((off + len))
  done
  [ -n "$moov" ] && [ $off -le "$size" ]
}

# JPEG: salta las cabeceras (la miniatura tiene su propio final) y busca el final de la imagen principal.
jpeg_ok() {
  size=$(stat -c %s "$1"); off=2; i=0
  [ "$(od -An -v -tx1 -N2 "$1" | tr -d ' \n')" = ffd8 ] || return 0   # otro formato con extension .jpg: no se juzga
  while [ $((off + 4)) -le "$size" ] && [ $i -lt 500 ]; do
    i=$((i + 1))
    h=$(dd if="$1" bs=1 skip=$off count=4 2>/dev/null | od -An -v -tx1 | tr -d ' \n')
    case "$h" in ffff*) off=$((off + 1)); continue ;; ff*) ;; *) return 1 ;; esac
    off=$((off + 2 + 0x$(echo "$h" | cut -c5-8)))
    case "$h" in ffda*)
      [ $off -lt "$size" ] || return 1
      last=$((size - 65536)); [ $last -gt $off ] || last=$off
      has_eoi "$1" $last || has_eoi "$1" $off
      return ;;
    esac
  done
  return 1
}
has_eoi() {
  [ "$(tail -c +$(($2 + 1)) "$1" | LC_ALL=C tr -cs '\377\331' '\n' | LC_ALL=C tr '\377\331' 'XY' | grep -c XY)" -gt 0 ]
}

# Se anota con la fecha de cambio para no volver a analizarlo ni avisar hasta que cambie.
hold() {
  echo "$changed|$1" >> "$WARNED"; log "INCOMPLETO ($2), se queda en el buzon: $1"
}

# Con la carga cortada (limite de bateria) Android cree que no hay cargador y limita las tareas en segundo plano:
# Google Fotos deja de subir a mitad de un lote. Aqui se sube ese limite.
# Android solo lee el ajuste cuando cambia, no al arrancar: por eso al inicio se borra y se vuelve a poner.
cuota() {
  k=job_scheduler_quota_controller_constants; w=86400000; m=1000000; v="allowed_time_per_period_ms=$w,max_execution_time_ms=86400000,rate_limiting_window_ms=60000"
  for b in active working frequent rare; do v="$v,window_size_${b}_ms=$w,max_job_count_$b=$m,max_session_count_$b=$m"; done
  v="$v,max_job_count_per_rate_limiting_window=$m,max_session_count_per_rate_limiting_window=$m"
  a=$(settings get global $k </dev/null)
  [ -z "$1" ] && [ "$a" = "$v" ] && return
  [ -n "$1" ] || echo "$(date '+%F %T') se repuso; habia: $a" > "$BASE/cuota.ultima"
  settings delete global $k </dev/null; settings put global $k "$v" </dev/null
}

# Resumen legible desde la carpeta de red.
status() {
  [ -f "$BASE/limpiar.sh" ] && /data/adb/magisk/busybox sh "$BASE/limpiar.sh" estado </dev/null >/dev/null 2>&1
  b=/sys/class/power_supply/battery; cap=$(cat /sys/class/power_supply/bms/capacity); t=$(($(cat $b/temp) / 10))
  set -- $(stat -f -c '%a %S' /data); free=$(($1 * $2 / 1073741824))
  pend=$(find "$SRC" -type f ! -path '*/.*' ! -name ESTADO.txt | wc -l)
  {
    echo "Buzon Pixel - $(date '+%F %T')"
    echo "Bateria: $cap %, $t C"
    echo "Espacio libre: $free GB"
    echo "Archivos en el buzon: $pend"
    cat "$BASE/nube.txt" 2>/dev/null
    [ "$t" -lt 45 ] || echo "ATENCION: temperatura alta"
    [ "$cap" -gt 20 ] || echo "ATENCION: bateria baja, revisar el cable"
    [ "$free" -ge 10 ] || echo "ATENCION: queda poco espacio"
    pgrep -f accd.sh >/dev/null || echo "ATENCION: el limitador de carga (ACC) no esta corriendo"
    echo; echo "Ultimos movimientos:"; tail -n 15 "$LOG"
  } | sed 's/$/\r/' > "$SRC/ESTADO.txt"
}

pass() {
  find "$SRC" -type f ! -path '*/.*' ! -name '~*' ! -path "*$NL*" | while IFS= read -r f; do
    ext=$(printf %s "${f##*.}" | tr 'A-Z' 'a-z')
    case "$ext" in
      jpg|jpeg|png|gif|webp|avif|heic|heif|dng|cr2|cr3|nef|arw|raf|orf|rw2|mp4|mov|m4v|avi|mkv|3gp|mts|m2ts) ;;
      *) [ -n "$EXTRA" ] && [ "$ext" = "$EXTRA" ] || continue ;;
    esac
    rel=${f#$SRC/}
    changed=$(stat -c %Z "$f" 2>/dev/null) || continue
    [ $(($(date +%s) - changed)) -ge "$QUIET" ] || continue
    grep -qxF "$changed|$rel" "$WARNED" && continue
    is_open "$rel" && continue
    [ -s "$f" ] || { hold "$rel" vacio; continue; }
    has_holes "$f" && { hold "$rel" "copia cortada"; continue; }
    case "$ext" in
      mp4|mov|m4v|3gp) video_ok "$f" || { hold "$rel" "video truncado"; continue; } ;;
      jpg|jpeg) jpeg_ok "$f" || { hold "$rel" "foto truncada"; continue; } ;;
    esac
    name=$(basename "$f" | tr '#%?' '___')
    stem=${name%.*}; suf=${name##*.}; dest="$DST/$name"; n=1
    while [ -e "$dest" ]; do dest="$DST/${stem}-$n.$suf"; n=$((n + 1)); done
    if mv "$f" "$dest"; then
      am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file://$dest" >/dev/null 2>&1 </dev/null
      log "$rel -> ${dest##*/}"
    fi
  done
}

[ -n "$ONCE" ] && { pass; exit; }

( cuota inicio ) >/dev/null 2>&1
n=0
while true; do
  pidof smbd >/dev/null || start_smbd
  iptables -t nat -C PREROUTING -p tcp --dport 445 -j REDIRECT --to-ports 4445 2>/dev/null ||
    iptables -t nat -A PREROUTING -p tcp --dport 445 -j REDIRECT --to-ports 4445
  pass
  [ $((n % 10)) -eq 0 ] && ( status )   # aparte: un error aqui no debe parar el buzon
  [ $((n % 10)) -eq 5 ] && ( cuota ) >/dev/null 2>&1   # cada 5 minutos: Google lo cambia poco despues de arrancar
  # Cada hora, la primera a los 5 minutos: si queda poco espacio, borra lo que ya esta en la nube.
  [ $((n % 120)) -eq 10 ] && [ -f "$BASE/limpiar.sh" ] && /data/adb/magisk/busybox sh "$BASE/limpiar.sh" borrar </dev/null >/dev/null 2>&1
  n=$((n + 1))
  sleep 30
done
