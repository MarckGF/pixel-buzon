#!/data/adb/magisk/busybox sh
# Pasa a la camara los archivos del buzon que ya terminaron de copiarse.
# Se ejecuta con el busybox de Magisk: el sh de Android calcula con 32 bits y falla por encima de 2 GB.
# Las variables se pueden cambiar desde fuera para probarlo sin tocar la camara.
SRC=${SRC:-/storage/emulated/0/Buzon}
DST=${DST:-/storage/emulated/0/DCIM/Camera}
BASE=${BASE:-/data/adb/pixel-buzon}
QUIET=${QUIET:-60}          # segundos sin cambios antes de mover
EXTRA=${EXTRA:-}            # extension adicional, solo para pruebas
LOTE_MAX=${LOTE_MAX:-600}    # si no paran de llegar archivos, no esperar al lote completo mas de esto
TRABADO=${TRABADO:-2700}      # segundos sin avanzar para dar por trabada la revision de Google Fotos
ONCE=${ONCE:-}              # 1 = una sola pasada y sin tocar Samba ni iptables
LOG=$BASE/mover.log
WARNED=$BASE/avisados
P=/data/data/com.termux/files/usr
VER=/storage/emulated/0/DCIM/Camera   # la camara, tal como la ve Android
DISCO=/mnt/pixel-disco                # solo si hay disco.uuid (ver disco.sh)
DISCO_OK=/dev/pixel-disco.ok
INTERNO=/data/media/0/Buzon           # el buzon de la memoria interna, aunque el disco lo tape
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

# MP4/MOV y HEIC/AVIF: recorre los bloques de primer nivel. Falla si alguno pasa del final o si falta el indice
# (moov en los videos, meta en las fotos).
cajas_ok() {   # archivo, indice en hexadecimal
  size=$(stat -c %s "$1"); off=0; moov=; i=0
  while [ $((off + 8)) -le "$size" ] && [ $i -lt 500 ]; do
    i=$((i + 1))
    h=$(dd if="$1" bs=1 skip=$off count=16 2>/dev/null | od -An -v -tx1 | tr -d ' \n')
    len=$((0x$(echo "$h" | cut -c1-8))); type=$(echo "$h" | cut -c9-16)
    [ "$type" = "$2" ] && moov=1
    [ $len -eq 0 ] && { off=$size; break; }
    [ $len -eq 1 ] && len=$((0x$(echo "$h" | cut -c17-32)))
    [ $len -ge 8 ] || break
    off=$((off + len))
  done
  [ -n "$moov" ] && [ $off -le "$size" ]
}
video_ok() { cajas_ok "$1" 6d6f6f76; }
heic_ok() {
  [ "$(dd if="$1" bs=1 skip=4 count=4 2>/dev/null)" = ftyp ] || return 0   # otro formato con esa extension: no se juzga
  cajas_ok "$1" 6d657461
}

# PNG: tiene que estar el bloque final (IEND). Algunos programas anaden datos despues.
png_ok() {
  [ "$(od -An -v -tx1 -N4 "$1" | tr -d ' \n')" = 89504e47 ] || return 0
  tail -c 65536 "$1" | grep -qa IEND || grep -qa IEND "$1"
}

# WebP y AVI: la cabecera dice cuanto mide el primer bloque.
riff_ok() {
  [ "$(dd if="$1" bs=1 count=4 2>/dev/null)" = RIFF ] || return 0
  h=$(od -An -v -tx1 -j4 -N4 "$1" | tr -d ' \n')
  [ $((0x$(echo "$h" | sed 's/\(..\)\(..\)\(..\)\(..\)/\4\3\2\1/') + 8)) -le "$(stat -c %s "$1")" ]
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

es_medio() {
  ext=$(printf %s "${1##*.}" | tr 'A-Z' 'a-z')
  case "$ext" in
    jpg|jpeg|png|gif|webp|avif|heic|heif|dng|cr2|cr3|nef|arw|raf|orf|rw2|mp4|mov|m4v|avi|mkv|3gp|mts|m2ts) ;;
    *) [ -n "$EXTRA" ] && [ "$ext" = "$EXTRA" ] ;;
  esac
}

# Google Fotos se salta archivos si llegan mientras trabaja: el lote pasa junto, cuando ya no llega nada mas.
lote_listo() {
  set -- $(find "$SRC" -type f ! -path '*/.*' ! -name '~*' ! -path "*$NL*" | while IFS= read -r f; do
    es_medio "$f" && c=$(stat -c %Z "$f" 2>/dev/null) || continue
    grep -qxF "$c|${f#$SRC/}" "$WARNED" || echo $(($(date +%s) - c))
  done | sort -n | sed -n '1p;$p')
  [ $# -gt 0 ] || return 1
  [ "$1" -ge "$QUIET" ] || [ "${2:-$1}" -ge "$LOTE_MAX" ]
}

escanear() { am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file://$1" >/dev/null 2>&1 </dev/null; }

# Ejecuta el trabajo de deteccion de la app, sin abrirla.
FOTOS=com.google.android.apps.photos
detectar() {
  id=$(dumpsys jobscheduler </dev/null | sed -n "s|.*JOB #[^/]*/\([0-9]*\): [0-9a-f]* $FOTOS/.*MediaMonitorJobSchedulerService.*|\1|p" | head -n 1)
  [ -n "$id" ] && cmd jobscheduler run -f $FOTOS $id </dev/null >/dev/null 2>&1
}

# Si el disco desaparece mientras la app revisa los archivos (por ejemplo, tras un reinicio), puede quedarse a medias.
# Si la cuenta no cambia en TRABADO segundos, se cierra su proceso en segundo plano y se le pide seguir. Hasta 3 veces.
# "am kill" no toca la app si alguien la tiene abierta. Se cuenta con el tiempo encendido: el reloj puede saltar al arrancar.
destrabar() {
  r=$(cat "$BASE/revisando" 2>/dev/null); [ "${r:-0}" -gt 0 ] 2>/dev/null || { rm -f "$BASE/destrabar.n"; return; }
  read -r h _ < /proc/uptime; h=${h%.*}
  set -- $(cat "$BASE/destrabar.n" 2>/dev/null)   # cuenta, desde cuando, intentos
  [ "$1" = "$r" ] && [ "$2" -le "$h" ] || { echo "$r $h 0" > "$BASE/destrabar.n"; return; }
  [ $((h - $2)) -ge "$TRABADO" ] && [ "$3" -lt 3 ] || return
  echo "$r $h $(($3 + 1))" > "$BASE/destrabar.n"
  am kill $FOTOS </dev/null >/dev/null 2>&1; sleep 3; detectar
  log "Google Fotos no avanzo en $((TRABADO / 60)) minutos con $r archivos por revisar: se reinicio su proceso ($(($3 + 1)))"
}

# Si la app no vio algun archivo, repetir el escaneo no la despierta: Android no avisa si nada cambio.
# Intentos impares: se ejecuta su propio trabajo de deteccion. Pares: se escribe en la lista de Android la misma fecha
# que ya tenia una foto; siempre la despierta, pero a veces repite trabajos durante un minuto. Ningun archivo se toca.
despertar() {
  falta=$(cat "$BASE/sin-ver" 2>/dev/null); [ "${falta:-0}" -gt 0 ] 2>/dev/null || { rm -f "$BASE/despertar.n"; return; }
  set -- $(cat "$BASE/despertar.n" 2>/dev/null)
  [ "$1" = "$falta" ] && k=$(($2 + 1)) || k=1
  [ $k -le 6 ] || return   # media hora sin resultado: es algo que la app no admite
  echo "$falta $k" > "$BASE/despertar.n"
  if [ $((k % 2)) -eq 1 ]; then
    escanear "$VER"   # por si tampoco lo tenia Android
    detectar && { log "Google Fotos no ha visto $falta archivos: se pidio la deteccion ($k)"; return; }
  fi
  for t in images video; do
    fila=$(content query --uri content://media/external/$t/media --projection _id:datetaken --where "_data like '$VER/%' and datetaken > 0" --sort "_id desc" </dev/null 2>/dev/null | head -n 1)
    id=$(echo "$fila" | sed -n 's/.*_id=\([0-9]*\).*/\1/p'); fecha=$(echo "$fila" | sed -n 's/.*datetaken=\([0-9]*\).*/\1/p')
    [ -n "$id" ] && [ -n "$fecha" ] || continue
    content update --uri content://media/external/$t/media/$id --bind datetaken:l:$fecha </dev/null >/dev/null 2>&1 || continue
    log "Google Fotos no ha visto $falta archivos: se le aviso con la fecha ($k)"; return
  done
}

# Se anota con la fecha de cambio para no volver a analizarlo ni avisar hasta que cambie.
hold() {
  echo "$changed|$1" >> "$WARNED"; log "INCOMPLETO ($2), se queda en el buzon: $1"
}

# Olvida las copias incompletas que ya se borraron o se repitieron, y cuenta las que siguen en el buzon.
incompletos() {
  : > "$BASE/avisados.tmp"
  while IFS= read -r l; do
    [ "$(stat -c %Z "$SRC/${l#*|}" 2>/dev/null)" = "${l%%|*}" ] && echo "$l" >> "$BASE/avisados.tmp"
  done < "$WARNED"
  mv -f "$BASE/avisados.tmp" "$WARNED"; wc -l < "$WARNED" > "$BASE/incompletos"
}

# Lo que se queda en el buzon porque no es foto ni video admitido, contado por extension: "3 .srt, 1 .webm".
sin_admitir() {
  find "$BUZ" -type f ! -path '*/.*' ! -name ESTADO.txt ! -path "*$NL*" | while IFS= read -r f; do
    f=${f##*/}; es_medio "$f" && continue
    case "$f" in *.*) echo ".$ext" ;; *) echo "sin extension" ;; esac
  done | sort | uniq -c | sort -rn | head -n 8 | awk '{ n = $1; sub(/^ *[0-9]+ /, ""); printf "%s%s %s", (NR > 1 ? ", " : ""), n, $0 }'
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
  despertar; destrabar
  b=/sys/class/power_supply/battery; cap=$(cat /sys/class/power_supply/bms/capacity); t=$(($(cat $b/temp) / 10))
  set -- $(stat -f -c '%a %S' "$VER"); free=$(($1 * $2 / 1073741824))
  BUZ=$SRC; if con_disco && ! disco_ok; then BUZ=$INTERNO; else incompletos; fi
  pend=$(find "$BUZ" -type f ! -path '*/.*' ! -name ESTADO.txt | wc -l)
  {
    echo "Buzon Pixel - $(date '+%F %T')"
    echo "Bateria: $cap %, $t C"
    echo "Espacio libre: $free GB"
    if con_disco; then disco_ok && echo "Disco externo: funcionando" || echo "ATENCION: falta el disco externo; lo que llegue espera en el telefono sin respaldarse"; fi
    echo "Archivos en el buzon: $pend"
    otros=$(sin_admitir); [ -z "$otros" ] || echo "No se respaldan, no son fotos ni videos admitidos: $otros"
    [ "$BUZ" != "$SRC" ] || head -n 10 "$WARNED" | sed 's/^[^|]*|/ATENCION: copia incompleta o danada, no se respaldo; copiala otra vez: /'
    cat "$BASE/nube.txt" 2>/dev/null
    [ "$t" -lt 45 ] || echo "ATENCION: temperatura alta"
    [ "$cap" -gt 20 ] || echo "ATENCION: bateria baja, revisar el cable"
    [ "$free" -ge 10 ] || echo "ATENCION: queda poco espacio"
    pgrep -f accd.sh >/dev/null || echo "ATENCION: el limitador de carga (ACC) no esta corriendo"
    echo; echo "Ultimos movimientos:"; tail -n 15 "$LOG"
  } | sed 's/$/\r/' > "$BUZ/ESTADO.txt"
}

# Con disco configurado se trabaja directamente en el. Si no esta disponible, no se mueve nada: todo espera.
con_disco() { [ -z "$ONCE" ] && [ -s "$BASE/disco.uuid" ]; }
disco_ok() { [ -e $DISCO_OK ] && grep -q " $DISCO ext4 rw," /proc/mounts; }

# Lo que llego a la memoria interna mientras faltaba el disco pasa a el, comparado antes de borrar el original.
traer() {
  find $INTERNO -type f ! -path '*/.*' ! -name '~*' ! -name ESTADO.txt ! -path "*$NL*" | while IFS= read -r f; do
    rel=${f#$INTERNO/}
    [ $(($(date +%s) - $(stat -c %Z "$f" 2>/dev/null || date +%s))) -ge "$QUIET" ] && ! is_open "$rel" || continue
    disco_ok || return
    d=$DISCO/Buzon/$rel; mkdir -p "${d%/*}"; [ ! -e "$d" ] || d=$DISCO/Buzon/$(date +%s)-${rel##*/}
    t=$DISCO/Buzon/.traer.tmp
    if cp -p "$f" "$t" && sync && cmp -s "$f" "$t" && mv "$t" "$d"; then rm -f "$f"; log "de la memoria interna al disco: $rel"
    else rm -f "$t"; log "ATENCION: no se pudo pasar al disco: $rel"; fi
  done
}

pass() {
  rm -f "$BASE/lote.tmp"
  lote_listo || return 0
  find "$SRC" -type f ! -path '*/.*' ! -name '~*' ! -path "*$NL*" | while IFS= read -r f; do
    es_medio "$f" || continue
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
      heic|heif|avif) heic_ok "$f" || { hold "$rel" "foto truncada"; continue; } ;;
      png) png_ok "$f" || { hold "$rel" "foto truncada"; continue; } ;;
      webp|avi) riff_ok "$f" || { hold "$rel" "archivo truncado"; continue; } ;;
    esac
    name=$(basename "$f" | tr '#%?' '___')
    stem=${name%.*}; suf=${name##*.}; dest="$DST/$name"; n=1
    while [ -e "$dest" ]; do dest="$DST/${stem}-$n.$suf"; n=$((n + 1)); done
    if mv "$f" "$dest"; then
      echo "${dest##*/}" >> "$BASE/lote.tmp"
      log "$rel -> ${dest##*/}"
    fi
  done
  [ -s "$BASE/lote.tmp" ] || return 0
  if [ "$(wc -l < "$BASE/lote.tmp")" -eq 1 ]; then escanear "$VER/$(cat "$BASE/lote.tmp")"; else escanear "$VER"; fi
}

[ -n "$ONCE" ] && { pass; exit; }

( cuota inicio ) >/dev/null 2>&1
n=0; pronto=
while true; do
  rm -f "$BASE/lote.tmp"
  pidof smbd >/dev/null || start_smbd
  iptables -w -t nat -C PREROUTING -p tcp --dport 445 -j REDIRECT --to-ports 4445 2>/dev/null ||
    iptables -w -t nat -A PREROUTING -p tcp --dport 445 -j REDIRECT --to-ports 4445
  if con_disco; then
    SRC=$DISCO/Buzon; DST=$DISCO/Camera
    if disco_ok; then e=1; traer; pass; else e=0; fi
  else e=; pass; fi
  [ -s "$BASE/lote.tmp" ] && pronto=$((n + 3))   # unos 90 s despues de un lote se mira si la app lo vio
  if [ $((n % 10)) -eq 0 ] || [ "$n" = "$pronto" ] || [ "$e" != "$ant" ]; then ( status ); fi; ant=$e   # aparte: un error aqui no debe parar el buzon
  [ $((n % 10)) -eq 5 ] && ( cuota ) >/dev/null 2>&1   # cada 5 minutos: Google lo cambia poco despues de arrancar
  # Cada hora, la primera a los 5 minutos: si queda poco espacio, borra lo que ya esta en la nube.
  [ $((n % 120)) -eq 10 ] && [ -f "$BASE/limpiar.sh" ] && /data/adb/magisk/busybox sh "$BASE/limpiar.sh" borrar </dev/null >/dev/null 2>&1
  n=$((n + 1))
  # 30 segundos entre pasadas; Samba se revisa cada 5 porque disco.sh lo cierra al poner o quitar el disco
  for k in 1 2 3 4 5 6; do sleep 5; pidof smbd >/dev/null || start_smbd; done
done
