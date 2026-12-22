#!/system/bin/sh
# Descarga la bateria hasta 70 % y devuelve el control a ACC.
# Lee bms/capacity: battery/capacity va varios puntos por detras de la carga real.
S=/sys/class/power_supply
[ "$(cat $S/bms/capacity)" -gt 72 ] || exit 0
trap 'echo 1 > $S/battery/charging_enabled' EXIT
trap 'exit 0' TERM INT HUP
echo 0 > $S/battery/charging_enabled
while [ "$(cat $S/bms/capacity)" -gt 70 ]; do sleep 20; done