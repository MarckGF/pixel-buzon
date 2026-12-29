# Cómo funciona por dentro

Para instalarlo, sigue el [README](README.md). Para el hub, el disco y la red por cable, [DOCK.md](DOCK.md). Para ver los recursos de la PC en el Pixel, [PANEL.md](PANEL.md). Para los avisos por Telegram, [AVISOS.md](AVISOS.md). Esto es para quien quiera entenderlo o modificarlo.

## 1. Cómo funciona

```
PC / dron / otros ──SMB 445──► iptables ──► smbd 4445 (usuario de Termux, contexto de app normal)
                                                 │
                                   /storage/emulated/0/Buzon
                                                 │  mover.sh (root), cada 30 s
                                   /storage/emulated/0/DCIM/Camera ──► Google Fotos
```

**`mover.sh`** mueve un archivo solo si cumple todo esto:
1. Es foto o video. `.SRT`, `.LRF` y demás se quedan en `Buzon`.
2. Lleva 60 s sin cambios (`ctime`) y ningún proceso de Termux lo tiene abierto.
3. No tiene huecos: Windows reserva el tamaño final desde el principio, así que una copia cortada parece completa.
4. Está entero, según su formato: MP4/MOV y HEIC/AVIF, bloques completos e índice; JPEG y PNG, el final de la imagen; WebP y AVI, el tamaño que dice su cabecera. Los demás (RAW, MKV, GIF, MTS) solo pasan por los puntos 2 y 3.

Lo que no pasa se queda en `Buzon` y se anota como `INCOMPLETO`. `ESTADO.txt` lo muestra mientras siga ahí, y también cuenta por extensión lo que no se respalda por su tipo. Los nombres repetidos reciben `-1`, `-2`. Las subcarpetas se aplanan. El lote sale completo, hasta unos 90 s después de terminar de copiarse; si no paran de llegar archivos, empieza a salir a los 10 minutos.

**Detección en Google Fotos:** la app puede saltarse archivos que llegan mientras trabaja. Vimos un lote de 14 que pasó en dos grupos: registró los 7 primeros y solo 1 de los otros 7. Los demás estaban bien en MediaStore, pero no aparecieron hasta que llegó otra foto, 18 minutos después. Causa probable, sin confirmar: se pierde el aviso de cambio. Por eso:
1. El lote pasa junto y se escanea una sola vez.
2. Unos 90 s después, `limpiar.sh estado` cuenta en `sin-ver` los archivos que la app no registró.
3. Si hay alguno, `mover.sh` (función `despertar`) lo intenta hasta 6 veces, una cada 5 minutos aprox. Las impares ejecutan el trabajo de detección de la app (`MediaMonitorJobSchedulerService`) con `cmd jobscheduler run -f`. Las pares escriben en MediaStore la misma fecha que ya tenía una foto, lo que genera un aviso sin tocar el archivo. Queda anotado en `mover.log` como `Google Fotos no ha visto`.

**Borrado automático:** cada hora, `mover.sh` llama a `limpiar.sh borrar`. En la base de Google Fotos (`gphotos0.db`), `dedup_key` es la huella SHA-1 del archivo en base64. El script copia la base, busca lo que consta en `remote_media` con la misma huella y tamaño, subida terminada, fuera de la papelera, con clave del servidor y sin nada en cola, y antes de borrar vuelve a calcular la huella del archivo real. Empieza por lo que llegó antes a la cámara, según la fecha del propio archivo (`ctime`), porque la que anota la app puede reiniciarse, y no toca lo que llegó hace menos de una hora. La consulta se hace aunque sobre espacio, para notar a tiempo si Google cambia el formato; el resultado queda en `limpieza.ultima`. Sin la palabra `borrar` solo simula.

**Subida en segundo plano:** con la carga cortada, Android cree que no hay cargador y limita las tareas de las apps en segundo plano (20 cada 10 minutos, y unos 10 minutos seguidos de trabajo). Google Fotos se detenía a mitad de un lote. `mover.sh` (función `cuota`) amplía esos límites con `job_scheduler_quota_controller_constants`. Android solo lee el ajuste cuando cambia, no al arrancar, y Google puede sobrescribirlo: por eso se pone en cada inicio y se revisa cada 5 minutos; la última corrección queda en `cuota.ultima`. Afecta a todas las apps. Google Fotos está además en la lista blanca de `deviceidle`.

**Estado de la nube:** `limpiar.sh estado` parte de los archivos que hay de verdad en la cámara, mira cuáles constan en la nube y avisa en `ESTADO.txt` de los que llevan más de 6 horas sin subir, aunque la app no los haya detectado, o superan los límites de Google. No se cuentan las filas de la app: puede conservar las de archivos ya borrados y taparían a uno sin respaldar.

**Tras reiniciar con disco externo**, Google Fotos puede registrar otra vez todos los archivos. Les pone una huella provisional (`fake:…` en `dedup_key`) hasta que calcula la real; con 121 archivos tardó unos 15 minutos y no volvió a subir ninguno. Mientras tanto no se sabe si están en la nube: `ESTADO.txt` dice `Google Fotos esta revisando` y el borrado automático no los toca. Causa probable, sin confirmar: Android revisa la cámara antes de que monte el disco y la ve vacía. Si el disco se desconecta durante esa revisión, la app puede quedarse a medias: cuando la cuenta no cambia en 45 minutos, `mover.sh` (función `destrabar`) cierra su proceso en segundo plano y le pide seguir, hasta 3 veces. También puede dejar en blanco el tamaño de algunos archivos; en ese caso basta la huella para darlos por respaldados.

**Batería:** `battery_charging_enabled=0` deja la batería en reposo y el teléfono vive del cable; es el que usa ACC. `charging_enabled=0` la descarga aunque haya cable; lo usa `bajar-a-70.sh` al arrancar si pasa de 72 %. La carga real es `bms/capacity`; `battery/capacity` va por detrás.

### Dónde está cada cosa

| Pieza | En el teléfono | Copia en la PC |
|---|---|---|
| Arranque | `/data/adb/service.d/pixel-buzon.sh` (relanza el mover si muere) | `telefono\pixel-buzon.sh` |
| Bucle principal | `/data/adb/pixel-buzon/mover.sh` (busybox de Magisk) | `telefono\mover.sh` |
| Borrado automático | `/data/adb/pixel-buzon/limpiar.sh` | `telefono\limpiar.sh` |
| Disco externo (opcional) | `/data/adb/pixel-buzon/disco.sh`; UUID en `disco.uuid` | `telefono\disco.sh` |
| Red por cable (opcional) | `/data/adb/post-fs-data.d/pixel-red.sh`; registro en `red-usb.log` | `telefono\pixel-red.sh` |
| Bajada de batería | `/data/adb/pixel-buzon/bajar-a-70.sh` | `telefono\bajar-a-70.sh` |
| Samba | `/data/data/com.termux/files/usr/etc/samba/smb.conf` y `users.map` | `telefono\smb.conf` (`@TERMUXUSER@` y `@SUBRED@` se rellenan al instalar) |
| Registro | `/data/adb/pixel-buzon/mover.log` (rota a 1 MB) | |
| Estado visible | `Buzon/ESTADO.txt`, cada 5 min aprox. | `\\IP-DEL-TELEFONO\buzon\ESTADO.txt` |
| ACC | `/data/adb/vr25/acc-data/config.txt` | |


## 2. Por qué se hizo así

| Decisión | Motivo |
|---|---|
| Magisk 30.6, no más nuevo | Con 31.1 la imagen medía 34,391,338 bytes y la partición 33,554,432 (Magisk issue 9808). Otro Pixel XL llegó con 31.1 funcionando; no sabemos cómo se instaló. |
| `smb3 directory leases = no` y `veto oplock files = /ESTADO.txt/` | `mover.sh` cambia los archivos por fuera de Samba, así que Windows no se enteraba: seguía mostrando la lista y el `ESTADO.txt` de antes, incluso `todo respaldado` con un lote pendiente. Con `oplocks = no` también se arregla, pero le quita la caché a todos los archivos. |
| `vfs objects = streams_xattr xattr_tdb` | Sin "flujos con nombre" (datos extra por archivo), la app Archivos de iPhone y iPad mostraba la carpeta como "Solo lectura", aunque los permisos estaban bien. `sdcardfs` no admite atributos extendidos, así que se guardan aparte, en `xattr.tdb`. No agregar `fruit`: con `xattr_tdb` falla al guardar `AFP_AfpInfo` y `AFP_Resource`. |
| `LEGACYSAR=true` | Sin eso el kernel no carga el ramdisk y no hay root. |
| Grabar sin probar en RAM | `fastboot boot` falla con `dtb not found`, incluso con la imagen original. |
| Samba en Termux | SMB moderno con clave, desde un repositorio conocido. |
| `smbd` sin root y con contexto de app | Si se compromete, queda limitado. Antes corría en el contexto de Magisk. |
| `valid users = (usuario de Termux) root` | Samba sin root ve a su propio usuario como `root`. |
| Termux en la lista blanca de `deviceidle` | Sin eso Android descarta sus paquetes de red. |
| `discharge_polarity=+` en ACC | Sin eso, ACC espera a que se desconecte el cable y nunca limita nada. |
| Buzón aparte, sin compartir la cámara | La app vería archivos a medio copiar. |
| Sin PIN | Con cifrado por archivo, nada arranca hasta desbloquear. |

## 3. Tropiezos conocidos

- `pidof smbd` solo ve al padre; los hijos se llaman `smbd: client …`. Usar `pgrep -u`.
- El `sh` de Android calcula con 32 bits: falla desde 2 GB.
- El `df` del busybox de Magisk parte la línea en dos al arrancar; usar `stat -f`. En ash, un error aritmético cierra el script entero.
- En el shell de Android, `r` es un alias: no usarlo como función.
- Los comandos root se mandan por la tubería a `adb shell su`; las comillas con `su -c` se rompen.
- **Instalar o actualizar paquetes de Termux como root deja mal las etiquetas SELinux** y Samba no arranca. El paso 5 lo corrige.
- `pragma quick_check` completo sobre la base de Google Fotos puede fallar por su índice de búsqueda (FTS), sin que haya daño: se comprueban solo las tablas que se usan.
- Repetir `MEDIA_SCANNER_SCAN_FILE` sobre un archivo que no cambió no despierta a Google Fotos: no se genera ningún aviso.
- Escribir en MediaStore a veces hace que Google Fotos repita su trabajo `UriTriggeredBackupJob` unas 5 veces por segundo. Siempre se detuvo solo, en 70 s como máximo. Por eso es la segunda opción.
- Al borrar por `/data/media`, el espacio puede no aparecer libre hasta reiniciar o vaciar la caché (`echo 2 > /proc/sys/vm/drop_caches`).
- El RTL8153 (`0bda:8153`) arranca en modo CDC, pero `cdc_ether` lo rechaza para cedérselo a `r8152`, que en este kernel es de 2014 y no conoce las revisiones nuevas. `pixel-red.sh` se lo asigna con `new_id`; los dos últimos valores (`0 0`) copian los ajustes genéricos del controlador.
- Al reconectar el cable, el kernel vuelve a poner `charging_enabled` en 1: hay que repetirlo.
- Para ver si Android frena la subida: `dumpsys jobscheduler`, buscar `WITHIN_QUOTA` en los trabajos de Google Fotos.
- `acc -t` se queda esperando si la batería está "Full".
- **Nunca borrar los archivos de bloqueo de pantalla desde root:** se pueden perder los datos cifrados.

## 4. Riesgos que quedan

1. Sin PIN, con bootloader desbloqueado y sin parches desde 2019: quien tenga el teléfono entra a la cuenta de Google.
2. Una PC autorizada por ADB tiene root.
3. Google Fotos es la única copia si se borran los originales; el borrado automático quita también la del teléfono.
4. Lo que pase de 10 GB (video) o 200 MB (foto) se queda sin respaldo; `ESTADO.txt` lo avisa.
5. El teléfono todavía se puede llenar: con archivos que Google no respalda, si llegan más rápido de lo que suben o si Google Fotos cambia el formato de su base. El borrado automático de Android está activado, sin plazo definido (90 días de fábrica, sin verificar).
6. Un JPEG al que solo le falte la vista previa final se da por bueno; la foto principal está entera.
7. El cifrado SMB puede reducir la velocidad: medimos 49 MB/s sin cifrar y 22 MB/s cifrado y recién reiniciado.
8. Google Fotos 8.4.0 pide como mínimo Android 10, justo el de este teléfono. Si Google sube ese mínimo, la app dejará de actualizarse y algún día podría dejar de funcionar. Conviene guardar una copia de su instalador.
