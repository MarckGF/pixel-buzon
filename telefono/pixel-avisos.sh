#!/system/bin/sh
# Lanza los avisos por Telegram (Magisk service.d). Va aparte del buzon: si esto falla, el respaldo sigue.
(
  until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
  while [ -s /data/adb/pixel-buzon/telegram.conf ]; do
    /data/adb/magisk/busybox sh /data/adb/pixel-buzon/avisos.sh
    sleep 60
  done
) </dev/null >/dev/null 2>&1 &
