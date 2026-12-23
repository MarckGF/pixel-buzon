#!/system/bin/sh
# Arranque del buzon (Magisk service.d). Si mover.sh termina por cualquier motivo, lo vuelve a lanzar.
(
  until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
  until [ -d /data/data/com.termux/files/usr/bin ] && [ -d /storage/emulated/0/Android ]; do sleep 10; done
  sleep 10
  # si la bateria esta por encima de 70 %, la baja una vez; ACC la mantiene despues
  sh /data/adb/pixel-buzon/bajar-a-70.sh &
  # disco externo, solo si esta configurado (disco.uuid)
  [ -s /data/adb/pixel-buzon/disco.uuid ] && ( while true; do /data/adb/magisk/busybox sh /data/adb/pixel-buzon/disco.sh; sleep 5; done ) &
  while true; do
    /data/adb/magisk/busybox sh /data/adb/pixel-buzon/mover.sh
    sleep 10
  done
) </dev/null >/dev/null 2>&1 &