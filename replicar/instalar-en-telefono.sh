#!/system/bin/sh
# Parte del paso 5 que se ejecuta en el telefono, como root. Uso: instalar.sh 192.168.1.
# Se puede repetir: conserva fotos, registro y copias antiguas.
SUB=$1
O=/data/local/tmp/buzon
H=/data/data/com.termux
P=$H/files/usr
D=/data/adb/pixel-buzon
fallo() { echo "FALLO: $*"; exit 1; }
case "$SUB" in [0-9]*.[0-9]*.[0-9]*.) ;; *) fallo "subred no valida: $SUB" ;; esac
[ -x $P/bin/apt-get ] || fallo "Termux no esta preparado"

T=$(stat -c %u $H)                                   # usuario de Termux: cambia en cada telefono
L=$(ls -Zd $H | sed 's/ .*//')                       # etiqueta SELinux de Termux: tambien cambia
U=$(su $T -c 'id -un')
echo "Usuario de Termux: $U ($T)"
termux() { su $T -g $T -G 3003 -G 1015 -G 1023 -G 9997 -c "export PREFIX=$P HOME=$H/files/home PATH=$P/bin TMPDIR=$P/tmp DEBIAN_FRONTEND=noninteractive; cd $H/files/home; $1"; }

echo "- Permisos y ahorro de energia"
pm grant com.termux android.permission.READ_EXTERNAL_STORAGE || fallo "permiso de lectura"
pm grant com.termux android.permission.WRITE_EXTERNAL_STORAGE || fallo "permiso de escritura"
dumpsys deviceidle whitelist +com.termux >/dev/null
dumpsys deviceidle whitelist +com.google.android.apps.photos >/dev/null   # sin esto deja de subir si nadie la abre

if [ ! -x $P/bin/smbd ]; then
  echo "- Instalando Samba"
  A="apt-get -y -o Dpkg::Options::=--force-confnew"
  termux "apt-get update && $A dist-upgrade && $A install samba" > /data/local/tmp/apt.log 2>&1
  [ -x $P/bin/smbd ] || { tail -15 /data/local/tmp/apt.log; fallo "no se instalo Samba (hay Internet?)"; }
  rm -f /data/local/tmp/apt.log
fi
echo "- Samba: $(termux 'smbd --version')"
if [ ! -x $P/bin/sqlite3 ]; then
  echo "- Instalando sqlite (para el borrado automatico)"
  termux "apt-get update && apt-get -y install sqlite" > /data/local/tmp/apt.log 2>&1
  [ -x $P/bin/sqlite3 ] || { tail -15 /data/local/tmp/apt.log; fallo "no se instalo sqlite (hay Internet?)"; }
  rm -f /data/local/tmp/apt.log
fi
termux "sqlite3 -version" >/dev/null || fallo "sqlite no funciona"

echo "- Configuracion"
termux "mkdir -p $P/etc/samba $P/var/log/samba $P/var/run/samba $P/var/lock/samba $P/var/lib/samba/private $P/var/cache/samba"
sed -e "s/@TERMUXUSER@/$U/" -e "s/@SUBRED@/$SUB/" $O/smb.conf > $P/etc/samba/smb.conf
echo "$U = pixel" > $P/etc/samba/users.map
chown $T:$T $P/etc/samba/smb.conf $P/etc/samba/users.map
grep -q '@' $P/etc/samba/smb.conf && fallo "quedan marcas sin sustituir en smb.conf"
chown $T:$T $O/.p; chmod 400 $O/.p; chmod 755 $O
termux "{ cat $O/.p; echo; cat $O/.p; echo; } | pdbedit -s $P/etc/samba/smb.conf -a -u $U -t" >/dev/null 2>&1
rm -f $O/.p
termux "pdbedit -s $P/etc/samba/smb.conf -L" 2>/dev/null | grep -q "^$U:" || fallo "no se creo el usuario de la carpeta"

echo "- Etiquetas SELinux (Samba corre como una app normal)"
chcon -hR "$L" $H/files || fallo "chcon"

echo "- Scripts"
mkdir -p $D /data/adb/service.d /storage/emulated/0/Buzon
put() { cp $1 $2.tmp && chmod 755 $2.tmp && chown 0:0 $2.tmp && mv -f $2.tmp $2 || fallo "copiar $2"; }
/data/adb/magisk/busybox sh -n $O/mover.sh || fallo "mover.sh esta danado"
/data/adb/magisk/busybox sh -n $O/limpiar.sh || fallo "limpiar.sh esta danado"
put $O/limpiar.sh $D/limpiar.sh
put $O/mover.sh $D/mover.sh
put $O/bajar-a-70.sh $D/bajar-a-70.sh
put $O/pixel-buzon.sh /data/adb/service.d/pixel-buzon.sh

echo "- Limite de carga"
B=/sys/class/power_supply/battery
[ -f $B/battery_charging_enabled ] && [ -f $B/charging_enabled ] && [ -f /sys/class/power_supply/bms/capacity ] || fallo "este modelo no tiene los interruptores de carga esperados"
[ -x /dev/.vr25/acc/acca ] || fallo "ACC no esta corriendo; reinicia el telefono y repite"
timeout 30 /dev/.vr25/acc/acca --set discharge_polarity=+ resume_capacity=60 pause_capacity=70 charging_switch="battery/battery_charging_enabled 1 0 --" </dev/null >/dev/null 2>&1
C=/data/adb/vr25/acc-data/config.txt
grep -q '^dischargePolarity=+' $C && grep -q '^capacity=(5 50 60 70 ' $C && grep -q '^chargingSwitch=(battery/battery_charging_enabled 1 0 --)' $C || fallo "ACC no guardo la configuracion"
sync
echo "INSTALACION_COMPLETA"
