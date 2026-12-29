# Opcional: hub con disco externo y red por cable

**No lo necesitas para que el buzón funcione.** Primero termina el [README](README.md) y comprueba que todo suba. Esto es para dejar el teléfono fijo en un hub USB-C.

| Pieza | Qué ganas | Qué no ganas |
|---|---|---|
| **Disco externo** | Más espacio, menos desgaste de la memoria interna y una copia local que dura mucho más | No hace falta si te basta con el borrado automático |
| **Red por cable** | Copiar más rápido desde la PC: medimos 93 MB/s, contra 22 MB/s por Wi-Fi | **No sube más rápido a Google.** Ahí manda tu Internet: en nuestras pruebas, unos 10 MB/s |

> ⚠️ **No conectes un cable de red al hub sin leer la sección 2.** Con el chip ASIX AX88179, muy común en estos hubs, el controlador que Android elige solo **daña los archivos sin avisar**. En nuestra prueba, un archivo de 40 MB llegó con el tamaño exacto y 84,343 bytes cambiados.

## 1. Con qué se probó

- Pixel XL con Android 10 y el buzón instalado.
- Hub UGREEN CM800 (red ASIX AX88179B, identificador USB `0b95:1790`) con un cargador USB-C PD de 65 W en su puerto de carga. El teléfono carga y usa el hub a la vez.
- **Otro Pixel XL, con otro dock:** red Realtek RTL8153 (`0bda:8153`) y SSD de 512 GB con adaptador Realtek RTL9210B.
- SSD externo de 500 GB. Con discos mecánicos, [otros usuarios](https://github.com/master-hax/pixel-backup-gang/issues/10) reportan calor y reinicios.

Otro hub puede comportarse distinto. El Pixel pequeño (`sailfish`) no está probado.

## 2. Red por cable

`pixel-red.sh` apaga el enlace automático de USB muy pronto en el arranque y conecta cada equipo con el controlador correcto: `cdc_ncm` en vez de `ax88179_178a` para el chip ASIX, y `cdc_ether` en vez de `r8152` para el Realtek RTL8153. **Un equipo USB que no sea hub, disco, teclado, ratón o red no funcionará** mientras esté activo.

Instálalo también si solo vas a usar el disco y tu hub tiene conector de red: así nadie lo conecta por error sin protección.

1. **Sin el hub**, conecta el teléfono a la PC con el cable USB y ejecuta:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\replicar\7-dock-opcional.ps1 -Red
   ```

2. Reinicia el teléfono.
3. **Desconecta el hub del teléfono y del cargador unos 10 segundos.** El chip recuerda el modo en que lo usaron mientras tenga corriente.
4. Conecta el hub al cargador y al teléfono, y después el cable de red.

Con el cable puesto, **Android apaga el Wi-Fi y la IP cambia**. Busca la nueva en tu router, resérvala y usa `\\IP-NUEVA\buzon`, con la misma clave. Espera a que el Wi-Fi se apague antes de leer la MAC: mientras los dos están activos, puede salir la del Wi-Fi. Si la IP nueva empieza con otros números (otra subred), repite el paso 5 de la instalación.

**Compruébalo antes de confiar en él:** copia un archivo grande a la carpeta, cópialo de vuelta con otro nombre y compara las dos huellas. Tienen que ser iguales. Usa un `.zip`: los que no son foto ni video se quedan en la carpeta.

```powershell
Get-FileHash .\original.zip, .\de-vuelta.zip
```

**Si tu dock no da red por cable**, mira `/data/adb/pixel-buzon/red-usb.log`. Si dice `no lo acepto` o `se deja sin controlador`, tu chip es otro: abre un issue con esas líneas. No conectes el controlador de fábrica a mano sin comparar huellas después.

**Para desactivarlo:** quita primero el cable de red, crea el archivo `/data/adb/pixel-buzon/no-red-usb` como root y reinicia.

## 3. Disco externo ⚠️ SE BORRA EL DISCO

Google Fotos no lee unidades extraíbles. `disco.sh` monta el disco y pone sus carpetas `Buzon` y `Camera` encima de las del teléfono, así que la app cree que están en la memoria interna. Es el mismo método de [pixel-backup-gang](https://github.com/master-hax/pixel-backup-gang).

**Antes de empezar**

- Espera a que `ESTADO.txt` diga `todo respaldado`. Las fotos que ya están en el teléfono quedan **tapadas** por el disco: no se borran, pero no se ven y siguen ocupando espacio. Si quieres recuperarlo, usa antes **Libera espacio en este dispositivo** en Google Fotos.
- El disco debe tener **una sola partición**. Mira *Una sola partición*, abajo.
- **Usa un cargador que alcance** para el teléfono, el disco y la red a la vez: PD de 45 W o más, mejor de un solo puerto. Calculamos unos 25 W de consumo, más lo que el dock aparte para sí. Si el dock se conecta y desconecta sin parar, desconecta todo, vuelve a conectarlo y prueba un cargador más potente: a un segundo Pixel XL le pasó más de 50 veces en 4 minutos y se estabilizó al hacer las dos cosas.
- **Vigila el calor el primer día.** Con carga rápida, el disco y muchas copias a la vez, un teléfono llegó a 46 °C y bajó solo a unos 40 °C en menos de 20 minutos. Déjalo ventilado.
- Si Android ofrece configurar o formatear la unidad, **no lo aceptes**.

**Una sola partición**

Los discos preparados en Windows suelen traer otra partición, reservada y de unos 16 MB, que ni el Explorador ni Administración de discos muestran. Para dejar una sola, conecta el disco a la PC, abre `diskpart` como administrador y escribe estas líneas **una por una**:

```
list disk
select disk N
detail disk
clean
convert mbr
create partition primary
exit
```

⚠️ `clean` **borra el disco elegido sin preguntar.** Cambia `N` por el número de tu disco externo y no sigas si `detail disk` no muestra su modelo y su tamaño. Sirve para discos de hasta 2 TB. Si Windows ofrece formatearlo, no hace falta: lo hace el script.

**Instalación**

El teléfono tiene un solo puerto USB y lo ocupa el hub, así que este paso se hace por Wi-Fi.

1. Con el teléfono en el cable USB de la PC, abre el acceso por red y anota la IP del teléfono:

   ```powershell
   .\herramientas\platform-tools\adb.exe tcpip 5555
   ```

   > Mientras esté abierto, cualquier PC de tu red puede pedir acceso y el teléfono preguntará en pantalla. No aceptes ninguna que no sea la tuya. Se cierra al reiniciar.

2. Desconecta el cable, conecta el hub con el disco, **sin cable de red**, y ejecuta con tu IP:

   ```powershell
   .\herramientas\platform-tools\adb.exe connect 192.168.x.x:5555
   powershell -ExecutionPolicy Bypass -File .\replicar\7-dock-opcional.ps1 -Disco
   ```

3. El script muestra el modelo y el tamaño del disco. **Comprueba que sea el correcto** y escribe `FORMATEAR`. Solo acepta discos conectados por USB, y no formatea uno que ya esté preparado.
4. Reinicia el teléfono.

✅ **Correcto si `ESTADO.txt` dice:** `Disco externo: funcionando`, con el espacio libre del disco. Repite después la prueba real de la sección 10 del README.

**Si el disco falta o falla**, no se pierde nada: lo que llegue espera en la memoria interna y pasa al disco cuando vuelva. `ESTADO.txt` lo avisa.

**Para desconectarlo**, lo más sencillo es apagar el teléfono. Para volver a la memoria interna, borra `/data/adb/pixel-buzon/disco.uuid` como root y reinicia.

**Windows no lee ese disco**, porque usa ext4. Para copiar algo de él, usa la carpeta de red o un equipo con Linux.

## 4. Mantenimiento con el hub puesto

Los scripts de `replicar\` necesitan llegar al teléfono. Apágalo, quita el hub, conéctalo por USB a la PC y enciéndelo. En el día a día basta con `ESTADO.txt`.

No dejes `adb` abierto a toda la red de forma permanente: una PC autorizada tiene control total del teléfono. **Nunca abras ese puerto en el router.**

## 5. Qué está probado y qué no

| Parte | Estado |
|---|---|
| Red con `cdc_ncm` | 2 x 100 MB de ida y vuelta y 500 MB de ida, idénticos |
| Red con `cdc_ether` (Realtek RTL8153) | 400 MB de ida y vuelta, idénticos, en un segundo Pixel XL |
| Disco | 5 GB escritos y leídos sin caché, idénticos |
| Google Fotos sube desde el disco | 26 archivos, el mayor de 728 MB, con tamaño original y sin gastar cuota |
| Vuelve solo tras reiniciar | Sí, en unos 52 segundos con hub y disco. En un segundo Pixel XL, unos 45 |
| Lote grande con disco y cable | 47 archivos (2.21 GB) en un segundo Pixel XL: completos en la nube unos 12 minutos después |
| Enciende solo al volver la corriente | Sí: apagado, sin cargador en el hub y conectado otra vez, encendió sin tocar botones |
| Desconexión del disco | Desconectado a mano mientras se escribía: falló solo el archivo en curso, los demás quedaron idénticos y volvió solo al conectarlo. Lo que llega mientras falta espera en la memoria interna y pasa al disco. La copia en curso se corta al irse y al volver el disco: hay que repetirla |
| `7-dock-opcional.ps1` y la instalación por `adb tcpip` | Sí, de principio a fin y con formateo de un disco real, en un segundo Pixel XL. Ahí la partición oculta se quitó desde el teléfono; las líneas de `diskpart` están **sin probar** |
| Volver al Wi-Fi al quitar el cable de red | Sí, en 3 segundos. Una vez, antes de esa prueba, hubo que encenderlo a mano |
