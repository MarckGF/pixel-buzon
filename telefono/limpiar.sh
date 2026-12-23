#!/data/adb/magisk/busybox sh
# Libera espacio borrando de la camara lo mas antiguo que ya esta en Google Fotos.
# Solo borra un archivo si la app tiene registrado en la nube EXACTAMENTE el mismo contenido (huella SHA-1 y tamano).
# Ante cualquier duda (base ilegible, app actualizada con otro formato, huella distinta) no borra nada.
# Uso: limpiar.sh            simulacion: dice que borraria, sin tocar nada
#      limpiar.sh borrar     borra de verdad (lo llama mover.sh cada hora)
#      limpiar.sh estado     no borra: deja en nube.txt cuanto esta en la nube, para ESTADO.txt
# Para desactivarlo: crear el archivo /data/adb/pixel-buzon/no-limpiar
DST=${DST:-/storage/emulated/0/DCIM/Camera}
BASE=${BASE:-/data/adb/pixel-buzon}
MIN_GB=${MIN_GB:-30}        # empieza a borrar con menos espacio libre que esto
META_GB=${META_GB:-40}      # y para al llegar a esto
ESPERA=${ESPERA:-3600}      # segundos minimos desde que el archivo llego a la camara
LIBRE_GB=${LIBRE_GB:-}      # solo para simular con otro espacio libre
MODO=${1:-simular}
TARDE=${TARDE:-21600}       # segundos sin subir para avisar en ESTADO.txt
MAX_FOTO=${MAX_FOTO:-200000000}; MAX_VIDEO=${MAX_VIDEO:-10000000000}   # limites de Google, en bytes
LOG=$BASE/mover.log
P=/data/data/com.termux/files/usr
SQL=${SQL:-$P/bin/sqlite3}
GP=${GP:-/data/data/com.google.android.apps.photos/databases}
TMPD=$BASE/limpiar.tmp
GB=1073741824

case "$MODO" in
  simular) log() { echo "$*"; } ;;
  borrar) [ -z "$LIBRE_GB" ] || { echo "LIBRE_GB es solo para simular"; exit 1; }
    log() { echo "$(date '+%F %T') $*" >> "$LOG"; } ;;
  estado) log() { :; } ;;
  *) echo "Uso: limpiar.sh [borrar|estado]"; exit 1 ;;
esac
# Resultado de la ultima revision automatica, para comprobar-en-telefono.sh
ultima() { [ "$MODO" != borrar ] || echo "$(date '+%F %T') $*" > "$BASE/limpieza.ultima"; }
no() {
  log "LIMPIEZA: no se borra nada: $*"; ultima "ERROR: $*"
  [ "$MODO" != estado ] || { echo "En la nube: no se pudo consultar ($*)" > "$BASE/nube.txt"; rm -f "$BASE/nube.firma" "$BASE/sin-ver" "$BASE/revisando"; }
  exit 1
}
[ "$MODO" = borrar ] && [ -e "$BASE/no-limpiar" ] && { ultima "desactivada"; exit 0; }

# Con disco externo configurado pero ausente no se consulta ni se borra nada.
if [ -s "$BASE/disco.uuid" ] && [ ! -e /dev/pixel-disco.ok ]; then
  [ "$MODO" != estado ] || { echo "En la nube: sin consultar, falta el disco externo" > "$BASE/nube.txt"; rm -f "$BASE/nube.firma" "$BASE/sin-ver" "$BASE/revisando"; }
  ultima "en pausa: falta el disco externo"; exit 0
fi

libre() { set -- $(stat -f -c '%a %S' "$DST"); echo $(($1 * $2)); }
if [ -n "$LIBRE_GB" ]; then hay=$((LIBRE_GB * GB)); else hay=$(libre); fi
[ "$hay" -gt 0 ] 2>/dev/null || no "no se pudo leer el espacio libre"
falta=$((META_GB * GB - hay))

# Copia de la base, para no tocar la de Google. Si cambio mientras se copiaba, se repite.
trap 'rm -rf "$TMPD"' EXIT
trap 'exit 1' TERM INT HUP
rm -rf "$TMPD"; mkdir -p -m 700 "$TMPD" || no "no se pudo crear la carpeta temporal"
db=$(ls -t $GP/gphotos[0-9]*.db 2>/dev/null | head -n 1)
[ -n "$db" ] || no "no encuentro la base de Google Fotos"
firma() { stat -c '%s %Y' "$db" "$db-wal" 2>/dev/null; }
if [ "$MODO" = estado ]; then   # si nada cambio desde la ultima vez y no falta nada, no hace falta copiar la base
  total=$(find "$DST" -maxdepth 1 -type f ! -name '.*' | wc -l)
  f="$total $(firma)"
  grep -qE ' faltan | revisando ' "$BASE/nube.txt" 2>/dev/null || [ "$f" != "$(cat "$BASE/nube.firma" 2>/dev/null)" ] || exit 0
fi
i=0; bien=
while [ $i -lt 5 ]; do
  i=$((i + 1)); antes=$(firma)
  cp "$db" "$TMPD/g.db" && { [ ! -e "$db-wal" ] || cp "$db-wal" "$TMPD/g.db-wal"; } && [ "$antes" = "$(firma)" ] && { bien=1; break; }
  sleep 2
done
[ -n "$bien" ] || no "Google Fotos esta escribiendo en su base; se intentara mas tarde"
sql() { LD_LIBRARY_PATH=$P/lib "$SQL" -batch -init /dev/null "$TMPD/g.db" "$1" 2>"$TMPD/error"; }
# Solo las tablas que se usan: el indice de busqueda de Google Fotos (FTS) puede dar error y no afecta.
for t in local_media remote_media media_key_proxy backup_item_status backup_queue; do
  r=$(sql "pragma quick_check($t)")
  [ "$r" = ok ] || no "la copia de la base no es valida en $t ($(echo "$r" | tail -n 1 | cut -c1-120)$(head -n 1 "$TMPD/error"))"
done

# Si el disco desaparece mientras la app revisa, puede dejar el tamano en blanco para siempre: entonces basta la huella.
# En la nube: subida terminada, completa, fuera de la papelera, con clave del servidor y sin nada pendiente.
NUBE="exists (select 1 from remote_media r join media_key_proxy k on k.local_id = r.media_key
  left join backup_item_status b on b.dedup_key = r.dedup_key and b.in_locked_folder = 0
  where r.dedup_key = l.dedup_key and (r.size_bytes = l.size_bytes or ifnull(l.size_bytes, 0) = 0)
  and r.state = 0 and r.upload_status = 100 and r.partial_backup = 0 and r.trash_timestamp is null
  and r.server_creation_timestamp > 0 and r.remote_url like 'https://%'
  and k.remote_media_key is not null and k.remote_media_key not like 'local:%'
  and (b.state is null or b.state = 1))
  and not exists (select 1 from backup_queue q where q.dedup_key = l.dedup_key)"
if [ "$MODO" = estado ]; then
  AQUI="l.filepath like '$DST/%' and l.state = 0 and l.trash_timestamp is null"
  si=$(sql "select count(*) from local_media l where $AQUI and $NUBE") && [ -n "$si" ] || no "la consulta fallo; quiza Google Fotos cambio su formato"
  [ "$si" -le "$total" ] || si=$total
  # Archivos que la app todavia no registro: con esto mover.sh sabe si tiene que despertarla
  vistos=$(sql "select count(distinct l.filepath) from local_media l where $AQUI"); sinver=$((total - ${vistos:-$total})); [ $sinver -gt 0 ] || sinver=0
  echo $sinver > "$BASE/sin-ver"
  # Tras un reinicio con disco externo la app vuelve a registrar todo con una huella provisional (fake:...) y tarda en
  # calcular la real. Mientras tanto no se sabe si estan en la nube: no es lo mismo que faltar.
  rev=$(sql "select count(distinct l.filepath) from local_media l where $AQUI and l.dedup_key like 'fake:%' and not ($NUBE)"); rev=${rev:-0}
  echo $rev > "$BASE/revisando"   # mover.sh mira si avanza
  falta=$((total - si - rev)); [ $falta -ge 0 ] || falta=0
  {
    if [ "$si" -eq "$total" ]; then echo "En la nube: $si de $total, todo respaldado"
    else
      m="En la nube: $si de $total"
      [ $falta = 0 ] || { m="$m, faltan $falta"; [ $sinver = 0 ] || m="$m ($sinver sin detectar)"; }
      [ "$rev" = 0 ] || m="$m; Google Fotos esta revisando $rev (normal tras un reinicio)"
      echo "$m"
    fi
    LARGO="(l.size_bytes > $MAX_VIDEO or (l.mime_type like 'image/%' and l.size_bytes > $MAX_FOTO))"
    sql "select 'ATENCION: supera el limite de Google y no se va a respaldar: ' || l.filename from local_media l where $AQUI and not ($NUBE) and $LARGO limit 10"
    sql "select 'ATENCION: lleva mas de ' || ($TARDE / 3600) || ' horas sin subir: ' || l.filename from local_media l
      where $AQUI and not ($NUBE) and not $LARGO and l.added_timestamp < (strftime('%s','now') - $TARDE) * 1000 order by l.added_timestamp limit 10"
  } > "$BASE/nube.tmp" && mv -f "$BASE/nube.tmp" "$BASE/nube.txt" && echo "$f" > "$BASE/nube.firma"
  exit 0
fi
# La antiguedad es la fecha en que el archivo llego a la camara (ctime): la que anota la app se reinicia cuando vuelve a
# registrar todo. Cada linea queda: fecha|1 si esta en la nube|huella|tamano|ruta, de lo mas antiguo a lo mas nuevo.
sql "select (case when l.state = 0 and l.trash_timestamp is null and $NUBE then 1 else 0 end) || '|' || ifnull(l.dedup_key, '') || '|' ||
  ifnull(nullif(l.size_bytes, 0), ifnull((select max(r.size_bytes) from remote_media r where r.dedup_key = l.dedup_key and r.state = 0), 0)) ||
  '|' || l.filepath from local_media l where l.filepath like '$DST/%'" > "$TMPD/filas" ||
  no "la consulta fallo; quiza Google Fotos cambio su formato ($(head -n 1 "$TMPD/error"))"
find "$DST" -maxdepth 1 -type f ! -name '.*' -exec stat -c '%Z|%n' {} + > "$TMPD/fechas" || no "no se pudieron leer las fechas de los archivos"
awk -v lim=$(($(date +%s) - ESPERA)) '
  NR == FNR { i = index($0, "|"); fecha[substr($0, i + 1)] = substr($0, 1, i - 1); next }
  { p = $0; for (k = 0; k < 3; k++) p = substr(p, index(p, "|") + 1)
    if ((p in fecha) && fecha[p] + 0 < lim + 0) print fecha[p] "|" $0 }' "$TMPD/fechas" "$TMPD/filas" | sort -t '|' -k1,1n -k5 > "$TMPD/viejos"
grep '^[0-9]*|1|' "$TMPD/viejos" | cut -d '|' -f 3- > "$TMPD/lista"
sin=$(grep -c '^[0-9]*|0|' "$TMPD/viejos")

# La consulta se hace siempre: asi, si Google cambia su formato, se sabe antes de que falte espacio.
if [ "$hay" -ge $((MIN_GB * GB)) ]; then
  t="$((hay / GB)) GB libres, no hace falta borrar; en la nube: $(wc -l < "$TMPD/lista"), sin respaldo: ${sin:-?}"
  ultima "$t"; [ "$MODO" = borrar ] || echo "$t"
  exit 0
fi

n=0; suma=0
while IFS='|' read -r huella tam f; do
  [ "$falta" -gt 0 ] || break
  case "$f" in "$DST"/*/*|*/../*) continue ;; "$DST"/*) ;; *) continue ;; esac
  [ -f "$f" ] && [ ! -L "$f" ] || continue
  [ "$(stat -c %s "$f")" = "$tam" ] || { log "LIMPIEZA: se conserva ${f##*/}: el tamano no coincide"; continue; }
  # La huella se calcula ahora, sobre el archivo real, no se toma de la base.
  real=$(sha1sum "$f" | cut -c1-40 | xxd -r -p | base64 | tr '+/' '-_' | tr -d '=\n')
  [ ${#real} -eq 27 ] && [ "$real" = "$huella" ] || { log "LIMPIEZA: se conserva ${f##*/}: el contenido no coincide con el de la nube"; continue; }
  if [ "$MODO" = borrar ]; then
    rm -f "$f" && [ ! -e "$f" ] || { log "LIMPIEZA: no se pudo borrar ${f##*/}"; continue; }
    am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d "file://$f" >/dev/null 2>&1 </dev/null
    log "BORRADO (ya esta en la nube): ${f##*/}"
  else
    echo "BORRARIA: ${f##*/} ($((tam / 1048576)) MB)"
  fi
  n=$((n + 1)); suma=$((suma + tam)); falta=$((falta - tam))
done < "$TMPD/lista"
log "LIMPIEZA ($MODO): $n archivos, $((suma / 1048576)) MB. Sin respaldo confirmado: ${sin:-?}"
ultima "$n archivos borrados, $((suma / 1048576)) MB"
[ "$falta" -le 0 ] || log "LIMPIEZA: no alcanza; faltan $((falta / 1048576)) MB por liberar"
