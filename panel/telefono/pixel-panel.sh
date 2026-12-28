#!/system/bin/sh
# Lanza el vigilante del panel (Magisk service.d). Va aparte del buzon: si esto falla, el respaldo sigue.
(
  until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
  sleep 20
  while [ -f /data/adb/pixel-panel/clave ] && [ ! -f /data/adb/pixel-panel/apagado ]; do
    /data/adb/magisk/busybox sh /data/adb/pixel-panel/vigilar.sh
    sleep 30
  done
) </dev/null >/dev/null 2>&1 &
