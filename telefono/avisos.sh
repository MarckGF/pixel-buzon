#!/data/adb/magisk/busybox sh
# Avisa por Telegram cuando algo falla, cuando se arregla y con un resumen diario. Solo lee: no toca fotos, disco ni Samba.
# Va aparte de mover.sh para que un error aqui no detenga el respaldo. No envia fotos ni nombres de archivos.
# La clave del bot y el chat estan en telegram.conf (TOKEN= y CHAT=), solo para root. Sin ese archivo no hace nada.
# Uso: avisos.sh            bucle, una revision por minuto (lo lanza pixel-avisos.sh)
#      avisos.sh resumen    envia el resumen ahora
# Para callarlo: crear /data/adb/pixel-buzon/no-avisos
# Opcional: vigila un servidor de la casa. servidor.ip lleva una linea por dato: IP, nombre, puerto web y una nota para el aviso.
# Solo la IP es obligatoria. Sin ese archivo no revisa nada.
BASE=${BASE:-/data/adb/pixel-buzon}
CONF=${CONF:-$BASE/telegram.conf}
HORA=${HORA:-21}                 # hora del resumen
PAUSA=${PAUSA:-60}
PASADAS=${PASADAS:-0}            # 0 = sin fin; otro valor, solo para pruebas
DISCO=${DISCO:-/mnt/pixel-disco}
DISCO_OK=${DISCO_OK:-/dev/pixel-disco.ok}
INTERNO=${INTERNO:-/data/media/0/Buzon}
PS=${PS:-/sys/class/power_supply}
ID=${ID:-/proc/sys/kernel/random/boot_id}
P_ACC=${P_ACC:-accd.sh}
P_SMB=${P_SMB:-smbd}
SALIDA=${SALIDA:-}               # solo para pruebas: escribe aqui en vez de enviar
PREFIJO=${PREFIJO:-}             # solo para pruebas: marca los mensajes
SONDEO=${SONDEO:-}               # solo para pruebas: archivo con lo que responde, en vez de preguntar a la red
BB=/data/adb/magisk/busybox
A=$BASE/avisos.d                 # un archivo por cada problema ya avisado
LOG=$BASE/avisos.log
mkdir -p "$A"

log() {
  [ "$(stat -c %s "$LOG" 2>/dev/null || echo 0)" -lt 102400 ] || mv -f "$LOG" "$LOG.1"
  echo "$(date '+%F %T') $*" >> "$LOG"
}
srv() { sed -n "$1p" "$BASE/servidor.ip" 2>/dev/null | tr -d '\r'; }
dato() { sed -n "s/^$1=//p" "$CONF" 2>/dev/null | tr -d '\r ' | head -n 1; }

# Devuelve error si Telegram no lo acepto: asi se intenta otra vez en la siguiente pasada.
enviar() {   # texto [silencio]
  if [ -n "$SALIDA" ]; then echo "[${2:-sonido}] $1" >> "$SALIDA"; return 0; fi
  # La direccion lleva la clave: va por la entrada, para que no aparezca en la lista de procesos.
  # Segundo intento sin el DNS de la casa (puede vivir en un servidor caido): asi el aviso sale de todos modos.
  for doh in '' 'doh-url = "https://1.1.1.1/dns-query"'; do
    resp=$(printf 'url = "https://api.telegram.org/bot%s/sendMessage"\n%s\n' "$(dato TOKEN)" "$doh" | /system/bin/curl -s --connect-timeout 10 -m 30 -K - \
      -d "chat_id=$(dato CHAT)" -d "disable_notification=$([ "$2" = silencio ] && echo true || echo false)" --data-urlencode "text=$PREFIJO$1" 2>/dev/null)
    case "$resp" in
      *'"ok":true'*) [ -z "$doh" ] || log "enviado sin usar el DNS de la casa"; [ -z "$fallando" ] || log "Telegram responde otra vez"; fallando=; return 0 ;;
      *'"error_code":'*) m="Telegram lo rechazo: codigo $(echo "$resp" | sed -n 's/.*"error_code":\([0-9]*\).*/\1/p')"; break ;;
      *) m="no se pudo llegar a Telegram" ;;
    esac
  done
  [ "$fallando" = "$m" ] || log "$m"; fallando=$m
  return 1
}

# clave, pasadas seguidas para avisar, estado (1 mal, 0 bien, vacio = no se sabe), mensaje, mensaje al arreglarse
revisar() {
  eval "mal=\${mal_$1:-0}; bien=\${bien_$1:-0}"
  case "$3" in 1) mal=$((mal + 1)); bien=0 ;; 0) bien=$((bien + 1)); mal=0 ;; *) return ;; esac
  eval "mal_$1=$mal; bien_$1=$bien"
  if [ "$mal" -ge "$2" ] && [ ! -e "$A/$1" ]; then
    enviar "⚠️ $4" && { echo "$4" > "$A/$1"; log "aviso: $1"; }
  elif [ "$bien" -ge 3 ] && [ -e "$A/$1" ]; then
    enviar "✅ $5" && { rm -f "$A/$1"; log "resuelto: $1"; }
  fi
}
si() { "$@" >/dev/null 2>&1 && echo 1 || echo 0; }
no() { "$@" >/dev/null 2>&1 && echo 0 || echo 1; }
estado_txt() { ls -t "$DISCO/Buzon/ESTADO.txt" "$INTERNO/ESTADO.txt" 2>/dev/null | head -n 1; }
cuantos() { n=$(grep -c "$1" "$BASE/nube.txt"); [ "$n" -lt 10 ] && echo "$n" || echo "10 o más"; }

# Solo si el servidor de la casa desaparece de la red; sus servicios ya los vigila el mismo.
# Responde 1 si no esta, 0 si esta, y nada si tampoco responde el router (entonces el problema es la red, no el servidor).
sin_servidor() {
  if [ -n "$SONDEO" ]; then set -- $(cat "$SONDEO"); else
    ip=$(srv 1 | tr -d ' '); pto=$(srv 3 | tr -d ' ')
    puerta=$(ip route show table all | sed -n 's/^default via \([0-9.]*\).*/\1/p' | head -n 1)
    set -- "$(si /system/bin/ping -c 3 -W 2 "$ip")"
    [ "$1" = 1 ] || set -- "$([ -n "$pto" ] && si /system/bin/curl -s -m 5 -o /dev/null "http://$ip:$pto/" || echo 0)" "$(si /system/bin/ping -c 3 -W 2 "${puerta:-0.0.0.0}")"
  fi
  # $1: responde al ping (o a la prueba siguiente); $2: responde el router
  if [ "$1" = 1 ]; then echo 0; elif [ "$2" = 1 ]; then echo 1; fi
}

pasada() {
  e=0; [ ! -s "$BASE/disco.uuid" ] || e=$(no [ -e "$DISCO_OK" ])
  revisar disco 3 "$e" "Falta el disco externo. Lo que copies espera en la memoria del teléfono, sin respaldarse." "El disco externo volvió."

  revisar corriente 3 "$(no grep -qx 1 "$PS/usb/online")" "El teléfono no recibe corriente. Revisa el cargador y su cable." "El teléfono recibe corriente otra vez."

  c=$(cat "$PS/bms/capacity" 2>/dev/null); e=
  [ -z "$c" ] || { [ "$c" -gt 20 ] || e=1; [ "$c" -le 25 ] || e=0; }
  revisar bateria 2 "$e" "Batería baja: $c %." "La batería se recuperó: $c %."

  t=$(cat "$PS/battery/temp" 2>/dev/null); e=
  [ -z "$t" ] || { [ "$t" -lt 450 ] || e=1; [ "$t" -ge 420 ] || e=0; }
  revisar calor 3 "$e" "El teléfono está muy caliente: $((${t:-0} / 10)) °C." "La temperatura volvió a lo normal: $((${t:-0} / 10)) °C."

  revisar carga 10 "$(no pgrep -f "$P_ACC")" "El limitador de carga (ACC) no está funcionando." "El limitador de carga (ACC) funciona otra vez."
  revisar carpeta 5 "$(no pgrep "$P_SMB")" "La carpeta de red está cerrada: no se pueden copiar archivos." "La carpeta de red funciona otra vez."

  f=$(estado_txt); e=1; [ -z "$f" ] || [ $(($(date +%s) - $(stat -c %Y "$f"))) -ge 1200 ] || e=0
  revisar detenido 2 "$e" "El buzón lleva más de 20 minutos sin actualizarse. Quizá se detuvo." "El buzón se está actualizando otra vez."

  e=; l=; grep -q '^En la nube: [0-9]' "$BASE/nube.txt" 2>/dev/null && { e=$(si grep -q 'horas sin subir' "$BASE/nube.txt"); l=$(si grep -q 'supera el limite' "$BASE/nube.txt"); }
  revisar tarde 1 "$e" "Archivos con más de 6 horas sin subir a Google Fotos: $(cuantos 'horas sin subir'). Los nombres están en ESTADO.txt." "Ya no hay archivos atrasados."
  revisar limite 1 "$l" "Archivos que superan el límite de Google y no se van a respaldar: $(cuantos 'supera el limite'). Los nombres están en ESTADO.txt." "Ya no hay archivos que superen el límite de Google."
  n=$(cat "$BASE/incompletos" 2>/dev/null); e=; [ -z "$n" ] || { [ "$n" = 0 ] && e=0 || e=1; }
  revisar incompletos 10 "$e" "Copias incompletas o dañadas en el buzón: ${n:-0}. No se respaldaron: cópialas otra vez. Los nombres están en ESTADO.txt." "Ya no hay copias incompletas en el buzón."
  g=$(sed -n 's/^Espacio libre: \([0-9]*\) GB.*/\1/p' "$f" 2>/dev/null); e=
  [ -z "$g" ] || { [ "$g" -ge 10 ] || e=1; [ "$g" -lt 12 ] || e=0; }
  revisar espacio 10 "$e" "Queda poco espacio: $g GB. Si se llena, no se podrán copiar más archivos." "Ya hay espacio otra vez: $g GB."
  revisar consulta 30 "$(si grep -q 'no se pudo consultar' "$BASE/nube.txt")" "No se puede comprobar qué está en Google Fotos. Quizá la app cambió." "Ya se puede comprobar otra vez qué está en Google Fotos."
  revisar limpieza 1 "$(si grep -q ERROR "$BASE/limpieza.ultima")" "El borrado automático no funciona. No borra nada, pero el espacio podría llenarse." "El borrado automático funciona otra vez."
  [ ! -s "$BASE/servidor.ip" ] || revisar servidor 3 "$(sin_servidor)" "El $serv no responde en la red: se apagó, se trabó o se desconectó.$(srv 4 | sed 's/^./ &/')" "El $serv responde otra vez."

  if [ "$(cat "$ID")" != "$(cat "$BASE/avisos.arranque" 2>/dev/null)" ]; then
    read -r up _ < /proc/uptime; h=$(date -d "@$(($(date +%s) - ${up%.*}))" '+%H:%M')
    if [ ! -e "$BASE/avisos.arranque" ] || enviar "🔄 El teléfono se reinició a las $h y el buzón ya está en marcha."; then cat "$ID" > "$BASE/avisos.arranque"; log "arranque anotado"; fi
  fi

  if [ "$(date +%H)" -ge "$HORA" ] && [ "$(cat "$BASE/avisos.resumen" 2>/dev/null)" != "$(date +%F)" ]; then
    resumen && { date +%F > "$BASE/avisos.resumen"; log "resumen enviado"; }
  fi
}

resumen() {
  f=$(estado_txt); set -- "$A"/*
  if [ -e "$1" ]; then s=sonido; r="⚠️ Resumen: hay problemas sin resolver"; for x in "$@"; do r="$r
- $(cat "$x")"; done; else s=silencio; r="✅ Todo bien"; fi
  r="$r

$(head -n 1 "$BASE/nube.txt" 2>/dev/null)
$(grep -E '^(Archivos en el buzon|Espacio libre|Bateria):' "$f" 2>/dev/null | tr -d '\r' | sed 's/buzon/buzón/; s/Bateria/Batería/; s/, \([0-9]*\) C$/, \1 °C/')"
  [ ! -s "$BASE/servidor.ip" ] || case "$(sin_servidor)" in 0) r="$r
S${serv#s}: en línea" ;; 1) r="$r
S${serv#s}: no responde" ;; esac
  enviar "$r" $s
}

[ -n "$SALIDA" ] || [ -s "$CONF" ] || exit 0
serv="servidor $(srv 2)"; serv=${serv% }
[ "$1" = resumen ] && { resumen; exit; }
# Recien arrancado todo parece faltar: se esperan 5 minutos desde el encendido.
[ -n "$SALIDA" ] || while read -r up _ < /proc/uptime && [ "${up%.*}" -lt 300 ]; do sleep 10; done
i=0
while [ "$PASADAS" = 0 ] || [ $i -lt "$PASADAS" ]; do
  [ -e "$BASE/no-avisos" ] || pasada
  i=$((i + 1)); sleep "$PAUSA"
done
