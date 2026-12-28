#!/system/bin/sh
# Abre el panel cuando la PC responde y lo cierra cuando deja de responder. Va aparte del buzon.
# Solo actua en los cambios: si apagas la pantalla o usas otra app con la PC encendida, no molesta.
D=/data/adb/pixel-panel
BB=/data/adb/magisk/busybox
APP=pixel.panel
abierto=0; fallas=0; calor=0
anotar() { [ "$(stat -c %s $D/panel.log 2>/dev/null || echo 0)" -gt 200000 ] && mv $D/panel.log $D/panel.log.1; echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> $D/panel.log; }
vive() { [ "$($BB timeout 4 $BB wget -q -O - "http://$PC:8770/vivo" 2>/dev/null)" = ok ]; }
al_frente() { dumpsys activity activities | grep mResumedActivity | grep -q "$APP/"; }
despierta() { dumpsys power | grep -q mWakefulness=Awake; }
grados() { cat /sys/class/power_supply/battery/temp 2>/dev/null || echo 0; }
abrir() {
  input keyevent KEYCODE_WAKEUP; wm dismiss-keyguard
  am start -n $APP/.Panel --es url "http://$PC:8770/#$(cat $D/clave)" >/dev/null 2>&1
  abierto=1; anotar "abierto: $1"
}
cerrar() {
  if al_frente && despierta; then am force-stop $APP; input keyevent KEYCODE_SLEEP; else am force-stop $APP; fi
  abierto=0; anotar "cerrado: $1"
}
anotar "vigilante iniciado"
while [ ! -f $D/apagado ]; do
  PC=$(cat $D/pc); t=$(grados)
  # Mas de 43 grados: se cierra y no vuelve hasta bajar de 40.
  if [ "$t" -ge 430 ] && [ $calor = 0 ]; then calor=1; [ $abierto = 1 ] && cerrar "calor $t"; fi
  [ "$t" -lt 400 ] && calor=0
  if vive; then
    fallas=0; [ $abierto = 0 ] && [ $calor = 0 ] && abrir "la PC responde"
  elif [ $abierto = 1 ]; then
    fallas=$((fallas + 1)); [ $fallas -ge 3 ] && cerrar "la PC no responde"
  fi
  sleep 5
done
[ $abierto = 1 ] && cerrar "desactivado"
anotar "vigilante detenido"
