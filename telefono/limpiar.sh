#!/data/adb/magisk/busybox sh
# Libera espacio borrando de la camara lo mas antiguo que ya esta en Google Fotos.
# Solo borra un archivo si la app tiene registrado en la nube EXACTAMENTE el mismo contenido (huella SHA-1 y tamano).
# Ante cualquier duda (base ilegible, app actualizada con otro formato, huella distinta) no borra nada.
# Uso: limpiar.sh            simulacion: dice que borraria, sin tocar nada
#      limpiar.sh borrar     borra de verdad (lo llama mover.sh cada hora)
# Para desactivarlo: crear el archivo /data/adb/pixel-buzon/no-limpiar
DST=${DST:-/storage/emulated/0/DCIM/Camera}
BASE=${BASE:-/data/adb/pixel-buzon}
MIN_GB=${MIN_GB:-30}        # empieza a borrar con menos espacio libre que esto
META_GB=${META_GB:-40}      # y para al llegar a esto
ESPERA=${ESPERA:-3600}      # segundos minimos desde que el archivo llego a la camara
LIBRE_GB=${LIBRE_GB:-}      # solo para simular con otro espacio libre
MODO=${1:-simular}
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
  *) echo "Uso: limpiar.sh [borrar]"; exit 1 ;;
esac
# Resultado de la ultima revision automatica, para comprobar-en-telefono.sh
ultima() { [ "$MODO" = simular ] || echo "$(date '+%F %T') $*" > "$BASE/limpieza.ultima"; }
no() { log "LIMPIEZA: no se borra nada: $*"; ultima "ERROR: $*"; exit 1; }
[ "$MODO" = borrar ] && [ -e "$BASE/no-limpiar" ] && { ultima "desactivada"; exit 0; }

libre() { set -- $(stat -f -c '%a %S' /data); echo $(($1 * $2)); }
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
i=0; bien=
while [ $i -lt 5 ]; do
  i=$((i + 1)); antes=$(firma)
  cp "$db" "$TMPD/g.db" && { [ ! -e "$db-wal" ] || cp "$db-wal" "$TMPD/g.db-wal"; } && [ "$antes" = "$(firma)" ] && { bien=1; break; }
  sleep 2
done
[ -n "$bien" ] || no "Google Fotos esta escribiendo en su base; se intentara mas tarde"
sql() { LD_LIBRARY_PATH=$P/lib "$SQL" -batch -init /dev/null "$TMPD/g.db" "$1" 2>"$TMPD/error"; }
[ "$(sql 'pragma quick_check')" = ok ] || no "la copia de la base no es valida ($(head -n 1 "$TMPD/error"))"

# En la nube: subida terminada, completa, fuera de la papelera, con clave del servidor y sin nada pendiente.
NUBE="exists (select 1 from remote_media r join media_key_proxy k on k.local_id = r.media_key
  left join backup_item_status b on b.dedup_key = r.dedup_key and b.in_locked_folder = 0
  where r.dedup_key = l.dedup_key and r.size_bytes = l.size_bytes
  and r.state = 0 and r.upload_status = 100 and r.partial_backup = 0 and r.trash_timestamp is null
  and r.server_creation_timestamp > 0 and r.remote_url like 'https://%'
  and k.remote_media_key is not null and k.remote_media_key not like 'local:%'
  and (b.state is null or b.state = 1))
  and not exists (select 1 from backup_queue q where q.dedup_key = l.dedup_key)"
VIEJO="l.filepath like '$DST/%' and l.added_timestamp < (strftime('%s','now') - $ESPERA) * 1000"
sql "select l.dedup_key || '|' || l.size_bytes || '|' || l.filepath from local_media l
  where $VIEJO and l.state = 0 and l.trash_timestamp is null and $NUBE order by l.added_timestamp" > "$TMPD/lista" ||
  no "la consulta fallo; quiza Google Fotos cambio su formato ($(head -n 1 "$TMPD/error"))"
sin=$(sql "select count(*) from local_media l where $VIEJO and not ($NUBE)")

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
