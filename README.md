# Convertir un Google Pixel de 2016 en buzón de respaldo a Google Fotos

> ⚠️ Esto **borra el teléfono**, quita protecciones de fábrica y anula cualquier garantía. Úsalo solo con un teléfono dedicado a esto y bajo tu responsabilidad. No es un proyecto de Google.

Al terminar tendrás una carpeta de red. Todo lo que copies en ella sube solo a Google Fotos, en calidad original y sin gastar cuota.

- **Tiempo:** 1 a 2 horas, casi todo esperas.
- **Borra el teléfono por completo.**
- Haz los pasos **en orden**. Cada script revisa lo anterior y se detiene con `[ALTO]` si algo no está bien. Si ves `[ALTO]`, lee la frase, corrige eso y repite el mismo paso. No te saltes ninguno.

---

## 1. ¿Sirve tu Pixel?

| Modelo | ¿Sirve? |
|---|---|
| **Pixel XL (2016)**, nombre interno `marlin` | Sí. Es el que está probado. |
| **Pixel (2016)**, nombre interno `sailfish` | Debería. Mismo sistema y misma generación, pero **nadie lo ha probado con esta guía**. |
| Pixel 2, 3, 3a, 4, 4a, 5 | **No** para esto. Según prensa especializada, hoy solo tienen ilimitado con compresión ("Ahorro de almacenamiento"). Los scripts se niegan a seguir. |
| Pixel 6 o posterior | **No.** |

Dos cosas que hacen que un Pixel de 2016 **no** sirva:

- **Es de Verizon.** La opción "Desbloqueo de OEM" sale en gris y no se puede activar. Compruébalo antes de comprarlo.
- **Batería inflada.** Si la pantalla está levantada o el teléfono no apoya plano, no lo uses: va a estar conectado al cargador siempre.

## 2. Qué necesitas

- El teléfono y un **cable USB de datos** (algunos cables solo cargan).
- Una PC con **Windows 10 u 11** y unos 6 GB libres.
- Wi-Fi, con la PC y el teléfono en la **misma red**.
- La cuenta de Google donde quieres guardar las fotos.
- **Opcional, para después:** un hub USB-C con disco externo o red por cable. Ver [DOCK.md](DOCK.md). No conectes un cable de red al hub sin leerlo.
- **Opcional, para después:** ver en la pantalla del Pixel los recursos de tu PC. Ver [PANEL.md](PANEL.md).
- **Opcional, para después:** que el Pixel te avise por Telegram si algo falla. Ver [AVISOS.md](AVISOS.md).
- Estos archivos: en esta página de GitHub, botón verde **Code → Download ZIP**. Luego clic derecho sobre el ZIP → **Extraer todo**. **No lo ejecutes desde dentro del ZIP.**

> El paso 8 crea un archivo `credenciales-….txt` con la clave de tu carpeta. **No lo compartas ni lo subas a Internet.**

### Cómo abrir la ventana de comandos

1. Abre en el Explorador de Windows la carpeta extraída, la que contiene `replicar` y `telefono`.
2. Haz clic en la barra de direcciones, escribe `powershell` y presiona Enter.
3. Se abre una ventana azul o negra. **Todos los comandos de esta guía se pegan ahí** (clic derecho para pegar) y se ejecutan con Enter.

### Si te ayuda una IA

Sirve cualquiera. Copia y pega esto al empezar:

> Quiero montar el proyecto https://github.com/MarckGF/pixel-buzon en mi Google Pixel de 2016. Lee `README.md` y `AGENTS.md` completos antes de contestar. Guíame paso a paso, un paso cada vez, y espera a que te diga qué salió en pantalla antes de seguir. No inventes comandos ni cambies versiones. Avísame antes de cualquier cosa que borre o grabe el teléfono.

- Si la IA no puede abrir enlaces, adjúntale esos dos archivos.
- Cuando algo falle, pásale el texto completo de la ventana, sobre todo la línea `[ALTO]`.
- **No le pegues el archivo `credenciales-….txt`** ni la contraseña de tu cuenta de Google. No las necesita.

### Prepara la PC

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\1-preparar-pc.ps1
```

Windows puede pedir permiso de administrador una vez, para el controlador USB: presiona **Sí**.

✅ **Correcto si termina en:** `PC lista.`

## 3. Prepara el teléfono

> Los nombres de los menús son los de un Pixel en **español de Latinoamérica**. Con el teléfono en español de España cambian un poco: "Ajustes" en vez de "Configuración", "Opciones para desarrolladores" en vez de "programadores".

En el teléfono:

1. Enciéndelo y conéctalo al Wi-Fi. No hace falta poner tu cuenta todavía, porque se va a borrar.
2. **Configuración → Sistema → Avanzada → Actualiz. del sistema.** Actualiza y repite hasta que diga que está al día (Android 10).
3. **Configuración → Acerca del dispositivo** (o "Acerca del teléfono"). Baja hasta el final y toca 7 veces seguidas **Número de compilación**, hasta que diga "¡Ya eres programador!".
4. **Configuración → Sistema → Avanzada → Opciones para programadores.** Activa:
   - **Desbloqueo de OEM**
   - **Depuración por USB**
5. Conéctalo a la PC. En el teléfono aparece "¿Permitir depuración por USB?": marca **Permitir siempre desde esta computadora** y toca **Permitir**.

En la PC:

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\2-revisar-telefono.ps1
```

✅ **Correcto si termina en:** `Telefono apto.` Este paso solo mira; no cambia nada.

### Si ya lo intentaste con otra guía

Los restos de otro intento (otro Magisk, otro Termux, módulos, permisos a medias) dan errores difíciles de entender. Lo más seguro es empezar limpio. **Esto borra el teléfono:** guarda antes lo que quieras conservar.

1. **Configuración → Sistema → Avanzada → Opciones de restablecimiento → Borrar todos los datos (restablecer la configuración de fábrica).**
2. **No vuelvas a bloquear el bootloader.** Si ya estaba desbloqueado, déjalo así.
3. Haz la sección 5, repite `2-revisar-telefono.ps1` y, si dice que ya está desbloqueado, salta la sección 4 y sigue con la 6. El paso 4 graba el arranque oficial con Magisk 30.6 encima del anterior.

Si instalaste otro sistema (LineageOS u otra ROM), esto no lo quita: primero hay que volver al Android oficial de Google, y esta guía no lo cubre.

## 4. Desbloquea el teléfono ⚠️ BORRA TODO

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\3-desbloquear.ps1
```

1. Escribe `BORRAR` (en mayúsculas) cuando lo pida.
2. **Mira el teléfono:** con los botones de volumen elige la opción de desbloquear (**Yes** o **UNLOCK THE BOOTLOADER**) y confirma con el botón de encendido.
3. Elige **Start** y presiona encendido.

El teléfono se borra y arranca como nuevo. Desde ahora, al encender verás un aviso de que el dispositivo no es seguro: **es normal**, continúa solo.

## 5. Configura el teléfono recién borrado

1. Pasa el asistente inicial: Wi-Fi y **tu cuenta de Google**.
2. Cuando ofrezca PIN, patrón o huella: **NO pongas ninguno** (Omitir). Con PIN, el buzón no volverá solo después de un corte de luz.
3. Repite los puntos 3, 4 y 5 de la sección 3 (opciones para programadores y depuración por USB), porque se borraron.
4. **No actualices nada de Magisk**, ni ahora ni nunca (sección 11).

> Sin PIN, cualquiera que tenga el teléfono en la mano entra a tu cuenta de Google. Déjalo en un lugar seguro y activa la verificación en dos pasos en tu cuenta.

## 6. Instala el root (Magisk)

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\4-root.ps1
```

1. Escribe `ACEPTO` para descargar la imagen oficial de Google (1.4 GB).
2. Espera. Comprueba que la descarga sea idéntica a la de Google y que la imagen quepa.
3. Escribe `GRABAR`. **No desconectes el cable.**

✅ **Correcto si dice:** `[OK] Magisk 30.6 funcionando`

> Guarda la carpeta `descargas\arranque\`. El archivo `boot.img` que contiene es lo que recupera el teléfono si algún día no arranca.

## 7. Da permiso de superusuario a la PC

1. En el teléfono, abre la app **Magisk** (el script ya la deja abierta).
2. Si pide **configuración adicional**, acepta. El teléfono se reinicia solo; espera a que encienda y vuelve a abrir Magisk. **No te saltes esto:** sin ello, el paso siguiente falla.
3. Si Magisk ofrece **actualizarse, di que no**.
4. Deja la pantalla del teléfono encendida y a la vista. En la PC, pega esto:

   ```powershell
   .\herramientas\platform-tools\adb.exe shell su -c id
   ```

5. En el teléfono sale una ventana de Magisk que **dura solo unos segundos**: toca **Conceder** (o "Permitir"), para siempre.

✅ **Correcto si la PC muestra una línea que empieza por:** `uid=0(root)`

Si dice `Permission denied`, no salió la ventana o se cerró: en la app **Magisk** → pestaña **Superusuario** → activa **Shell**, y repite el punto 4.

## 8. Instala el buzón

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\5-instalar-buzon.ps1
```

Tarda entre 5 y 15 minutos y **reinicia el teléfono una o dos veces**. No lo toques, salvo si **Play Protect** pregunta por Termux: toca **Más detalles → Instalar de todas formas**. Quédate cerca: si nadie contesta en unos 90 segundos, se cancela y hay que repetir el paso.

✅ **Correcto si dice:** `[OK] carpeta disponible: \\192.168.x.x\buzon`

Anota esa dirección. La clave queda en un archivo `credenciales-buzon-….txt` dentro de esta misma carpeta.

Si falla, se puede repetir las veces que haga falta: no borra fotos ni cambia la clave.

## 9. Activa Google Fotos (a mano)

1. **Play Store → Google Fotos → Actualizar.**
2. Abre Google Fotos y acepta el permiso para ver fotos y videos. Foto de perfil → **Configuración → Copia de seguridad**.
3. **Actívala** y comprueba que la cuenta sea la correcta.
4. **Calidad de la copia de seguridad: Calidad original.** Si no aparece la opción de calidad, es normal: Google la oculta en cuentas con ilimitado.
5. Datos móviles: desactivados.

## 10. Comprueba todo

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\6-comprobar.ps1
```

✅ **Correcto si termina en:** `Todo correcto.` El aviso `bajando a 70` es normal las primeras horas.

**Prueba real, obligatoria antes de borrar ningún original:**

1. En el Explorador de Windows escribe `\\192.168.x.x\buzon` (tu dirección). Usuario `pixel` y la clave del archivo de credenciales.
2. Copia **una foto y un video**.
3. Espera unos 2 minutos: desaparecen de la carpeta los dos juntos. Eso significa que pasaron a la cámara.
4. Cuando hayan subido, ábrelos en [photos.google.com](https://photos.google.com), presiona la **ⓘ** y comprueba dos cosas: que la resolución sea la original y que **no ocupen espacio**.

**Desde un iPhone o iPad**, con la app Archivos y en la misma red:

1. **Explorar → ⋯ → Conectarse al servidor** → `smb://192.168.x.x` (tu dirección), como **usuario registrado**: `pixel` y la misma clave.
2. En Fotos, elige las que quieras → **Compartir → Guardar en Archivos** → `buzon`. No cierres la app hasta que termine.

No es automático: hay que elegir las fotos cada vez. Antes de borrar algo del iPhone, revisa `ESTADO.txt`.

**Últimos dos detalles:**

- **Reserva la IP del teléfono en tu router** ("reserva DHCP" o "IP fija"). Si no, un día cambiará y la carpeta dejará de aparecer. Si cambia, repite la sección 8: la clave se conserva.
- **Prueba el corte de luz:** apaga el teléfono, desconecta el cable y conéctalo a un cargador. Debería encender solo, y la carpeta volver en alrededor de un minuto.

---

## 11. Reglas para no romperlo

| No hagas esto | Por qué |
|---|---|
| Actualizar Magisk por encima de 30.6 | Las versiones nuevas no caben en la partición de arranque. |
| Poner PIN, patrón o huella | Tras un reinicio, el buzón no arranca hasta que alguien lo desbloquee. |
| Borrar fotos una a una en la app Google Fotos | **También las borra de la nube.** El espacio se libera solo (ver *Borrado automático*, abajo). Si quieres hacerlo a mano: foto de perfil → **Libera espacio en este dispositivo**. |
| Volver a bloquear el bootloader | Con el arranque modificado, el teléfono puede no volver a encender. |
| Conectar un hub con cable de red sin preparar el teléfono | Con un chip muy común, los archivos llegan **dañados sin ningún aviso**. Ver [DOCK.md](DOCK.md). |
| Actualizar paquetes de Termux a mano | Si lo haces, repite después la sección 8, que corrige los permisos. |

**Límites:** 10 GB por video y 200 MB por foto (los pone Google). Lo que pase de ahí se queda en el teléfono **sin respaldo**; `ESTADO.txt` te avisa.

**Cómo vigilarlo:** abre `ESTADO.txt` en la carpeta de red. Muestra batería, temperatura, espacio, últimos movimientos y **cuántos archivos ya están en la nube**. No borres originales hasta que diga `todo respaldado`, **la hora de arriba sea posterior a tu copia** y no haya ninguna línea `ATENCION`: una `copia incompleta` se queda en el buzón y no cuenta como respaldada. También dice qué archivos no se respaldan por su tipo. Si dice `sin detectar`, Google Fotos todavía no vio esos archivos: el buzón se lo recuerda solo, hasta 6 veces en unos 30 minutos. Si dice `Google Fotos esta revisando`, espera: es normal tras un reinicio con disco externo, y con 121 archivos tardó unos 15 minutos. Se actualiza cada 5 minutos, más o menos. Si la hora no avanza en 10 minutos, algo se paró.

### Borrado automático

Para que el teléfono no se llene, el buzón revisa cada hora el espacio. Con **menos de 30 GB libres**, borra del teléfono lo más antiguo que ya está en Google Fotos y para al llegar a 40 GB. En la nube no borra nada.

- Solo borra un archivo si Google Fotos tiene registrado **exactamente el mismo contenido**, con la subida terminada y fuera de la papelera. Ante la duda, no borra.
- ⚠️ Después, **Google Fotos es la única copia**, salvo que guardes los originales en otro lado.
- Para ver qué borraría si quedaran 5 GB, sin borrar nada:

  ```powershell
  "LIBRE_GB=5 /data/adb/magisk/busybox sh /data/adb/pixel-buzon/limpiar.sh`n#" | .\herramientas\platform-tools\adb.exe shell su
  ```

- **Para desactivarlo:**

  ```powershell
  "touch /data/adb/pixel-buzon/no-limpiar`n#" | .\herramientas\platform-tools\adb.exe shell su
  ```

  Para activarlo de nuevo, lo mismo con `rm` en lugar de `touch`.

## 12. Problemas y soluciones

| Qué pasa | Qué hacer |
|---|---|
| "No veo ningún teléfono" | Otro cable u otro puerto USB. Desbloquea la pantalla y acepta el permiso de depuración. |
| "No aparece en modo fastboot" | Repite la sección 2 (controlador) y prueba otro puerto USB. |
| "Desbloqueo de OEM" en gris | Conéctalo al Wi-Fi, espera unos minutos y reinicia. Si sigue igual, es de operadora y no sirve. |
| "Google no lista una imagen para…" | El teléfono no está en la última versión. Actualízalo (sección 3). **No uses una imagen de otra versión.** |
| "NO CABE" | Estás usando otro Magisk. Tiene que ser 30.6. No se ha grabado nada. |
| **El teléfono no arranca** | Ver *Recuperación*, abajo. |
| La carpeta no aparece en Windows | ¿Cambió la IP? Ejecuta la sección 10: te dice la actual. |
| La sección 10 sale bien en el teléfono, pero la PC no llega a la carpeta | La PC y el teléfono deben estar en la misma red: nada de Wi-Fi de invitados, y apaga la VPN de la PC. |
| "Falta la configuracion adicional de Magisk" | Haz los puntos 1 y 2 de la sección 7. |
| Windows rechaza la clave | Panel de control → Administrador de credenciales → borra la de esa IP y vuelve a entrar. |
| Un archivo no sale del buzón | El lote sale completo cuando pasa 1 minuto sin que llegue nada más, o a los 10 minutos si no para de llegar. Después, mira `ESTADO.txt`. Si dice `copia incompleta` o `INCOMPLETO`, la copia se cortó: bórralo y cópialo otra vez. Si dice `No se respaldan`, es un tipo de archivo que el buzón no admite. Los `.SRT` y `.LRF` del dron se quedan ahí a propósito. |
| Sale del buzón pero no sube | Mira en `ESTADO.txt` cuántos faltan: los videos grandes tardan. Si dice `sin detectar` y no se corrige en media hora, copia otra foto o abre Google Fotos. Si el número no avanza en una hora, ejecuta la sección 10, abre Google Fotos, mira si pide algo y revisa la sección 9. |
| "Borrado automatico" sale en `[MAL]` | Repite la sección 8. Si dice `la consulta fallo`, Google Fotos cambió su formato: no se borra nada, pero vigila el espacio y libéralo a mano. |
| Windows muestra archivos que ya salieron de la carpeta, o `ESTADO.txt` con una hora vieja | Windows guardaba una copia y no se enteraba de los cambios. Está corregido desde el 28 de diciembre de 2026: si instalaste antes, descarga otra vez el repositorio, copia a la carpeta nueva tu archivo `credenciales-….txt` (si no, se crea otra clave) y las carpetas `herramientas` y `descargas`, y repite la sección 8. Con la corrección, la lista puede tardar unos 10 segundos. |
| El iPhone o iPad dice "Solo lectura" en la carpeta | Está corregido desde el 28 de diciembre de 2026. Si instalaste antes, actualiza como en la fila anterior. Después, en Archivos, desconecta el servidor, reinicia el iPhone y vuelve a conectarte. |
| "Subida en segundo plano" sale en `[MAL]` | Es normal justo después de activar la copia de seguridad o de reiniciar. Espera 10 minutos y repite la sección 10; si sigue igual, repite la sección 8. |
| La batería no baja de 73 % en un día | Ejecuta la sección 10 y mira las líneas de ACC. |

### La carpeta dice que no tienes permiso

Suele confundir porque hay **varios permisos distintos**, y tener uno no da los demás:

| Permiso | Quién lo da | En esta guía |
|---|---|---|
| Superusuario | Magisk, aplicación por aplicación. Tener root no se lo da a todas. | Sección 7 |
| Almacenamiento de Termux | Android | Paso 5, automático |
| SELinux: bloquea aunque los permisos normales estén bien | Android | Paso 5 corrige las etiquetas. **No hace falta desactivarlo.** |
| Puerto 445, el que usa Windows | Reservado a root | Samba usa el 4445 y se redirige |
| Usuario y clave de la carpeta | Samba. **No** es la cuenta de Google ni la de Windows. | Archivo `credenciales-….txt` |

1. Ejecuta `6-comprobar.ps1`. Entra en la carpeta y prueba a escribir, leer y borrar; si algo falla, dice cuál de las tres.
2. **Si dice que no deja entrar**, es la clave: borra la guardada en el Administrador de credenciales de Windows, cierra sesión en Windows y vuelve a entrar.
3. **Si deja entrar pero no escribir**, repite `5-instalar-buzon.ps1`, que vuelve a poner los permisos.
4. **Si sigue igual**, lo más probable es que haya restos de otra guía: ver la sección 3.

### Recuperación si no arranca

No borra tus datos; solo quita el root. Cambia `marlin` por `sailfish` si es el Pixel pequeño.

1. Mantén presionado el botón de encendido hasta que se apague. Luego mantén presionados **volumen abajo + encendido** hasta ver el menú de arranque.
2. Conéctalo a la PC y pega:

   ```powershell
   .\herramientas\platform-tools\fastboot.exe flash boot ".\descargas\arranque\marlin-QP1A.191005.007.A3\boot.img"
   .\herramientas\platform-tools\fastboot.exe reboot
   ```

---

## 13. Versiones exactas

Usa estas. Los scripts las descargan y comprueban su suma SHA-256.

### En la PC

| Qué | Versión | Dónde queda | ¿Se instala en Windows? |
|---|---|---|---|
| Windows (donde se probó) | 11 Pro, 10.0.26300 | | |
| Windows PowerShell | 5.1 | Viene con Windows | |
| Android platform-tools (`adb`, `fastboot`) | 37.0.3-16887417 | `herramientas\platform-tools` | No, es portátil |
| **Controlador USB de Google** | r13 (`android_winusb.inf`, 11.0.0.0) | `descargas\usb_driver` | **Sí. Es lo único instalado.** |

Windows también guarda la clave de la carpeta en el Administrador de credenciales, si marcas "Recordar".

Para quitar el controlador: `pnputil /enum-drivers`, busca `android_winusb.inf`, anota su nombre `oemNNN.inf` y, como administrador, `pnputil /delete-driver oemNNN.inf /uninstall`. El resto se quita borrando la carpeta.

### En el teléfono

| Qué | Versión | Para qué | SHA-256 del archivo |
|---|---|---|---|
| Android | 10, `QP1A.191005.007.A3` | Sistema oficial; no se cambia | marlin: `bef6653301371b66bd7fca968cf52013c0bf6862f0c7a70a275b0f0d45ab3888`<br>sailfish: `d455265945bb936a653730031af7d7a4aba70dc0c775024666a53491c9833b61` |
| Bootloader / radio | `8996-012001-1908071822` / `8996-130361-1905270421` | Vienen con Android | |
| Magisk | **30.6** (30600) | Root | `f1ffc3c9a5614c251ba6bada308163acc3c3d844cf01d33f55a8bc151adc34ce` |
| ACC | 2023.10.16 (202310160) | Limita la batería a 70 % | `fe071f77a6300f1c14aee1ffc8e22452e448635a7a40e6d97480f3b44fb8c795` |
| Termux (F-Droid) | código 1002 | Entorno donde corre Samba | `e6265a57eb5ca363808488e3b01955958bed93bc0c8a0d281849b363b11027ec` |
| Samba (repositorio de Termux) | 4.25.4 | La carpeta de red | Se instala la vigente ese día |
| sqlite (repositorio de Termux) | 3.55.0 | Consultar qué está en la nube antes de borrar | Se instala la vigente ese día |
| Google Fotos | 8.4.0 | Sube a la nube | Play Store |
| Scripts propios | carpeta `telefono\` | Mover archivos, borrado automático, batería, estado | |

## 14. Qué hace cada script

| Script | Qué cambia |
|---|---|
| `1-preparar-pc.ps1` | Descarga herramientas. Instala el controlador USB. |
| `2-revisar-telefono.ps1` | Nada. |
| `3-desbloquear.ps1` | **Borra el teléfono.** Pide escribir `BORRAR`. |
| `4-root.ps1` | Graba el arranque modificado. Pide escribir `GRABAR`. También activa el encendido al recibir corriente. Con `-SoloParchar` prepara la imagen y no graba. |
| `5-instalar-buzon.ps1` | Instala ACC, Termux, Samba, sqlite y los scripts. Usa `instalar-en-telefono.sh`. |
| `6-comprobar.ps1` | Nada. Crea y borra un archivo de prueba en la carpeta. Usa `comprobar-en-telefono.sh`. |
| `7-dock-opcional.ps1` | Opcional, para hub y disco. Con `-Disco` **borra el disco externo** si no está preparado; pide escribir `FORMATEAR`. Ver [DOCK.md](DOCK.md). |
| `8-panel-opcional.ps1` | Opcional. Muestra en el Pixel los recursos de la PC. Compila un programa, crea una regla del firewall y una tarea en Windows, e instala una app en el teléfono. Ver [PANEL.md](PANEL.md). |
| `9-avisos-opcional.ps1` | Opcional. Avisos por Telegram. Pide la clave de tu bot y la guarda solo en el teléfono. Ver [AVISOS.md](AVISOS.md). |

### Los comandos importantes, por si hay que hacerlo a mano

```powershell
# Desbloquear (BORRA TODO)
adb reboot bootloader
fastboot flashing unlock

# Modificar el arranque: LEGACYSAR=true es imprescindible en estos modelos
#   (dentro del telefono, con los archivos de Magisk 30.6 y boot.img en la misma carpeta)
KEEPVERITY=true KEEPFORCEENCRYPT=true PATCHVBMETAFLAG=false RECOVERYMODE=false LEGACYSAR=true sh boot_patch.sh boot.img

# Grabarlo y activar el encendido al recibir corriente
fastboot flash boot magisk_boot.img
fastboot oem off-mode-charge 0
fastboot reboot

# ACC
magisk --install-module acc.zip
acca --set discharge_polarity=+ resume_capacity=60 pause_capacity=70 charging_switch="battery/battery_charging_enabled 1 0 --"

# Termux: permisos y exencion de ahorro de energia
pm grant com.termux android.permission.READ_EXTERNAL_STORAGE
pm grant com.termux android.permission.WRITE_EXTERNAL_STORAGE
dumpsys deviceidle whitelist +com.termux

# Google Fotos: que no deje de subir en segundo plano (el otro ajuste lo pone mover.sh en cada arranque)
dumpsys deviceidle whitelist +com.google.android.apps.photos
```

`fastboot boot` (probar la imagen sin grabarla) **no funciona** en el Pixel XL, ni siquiera con la imagen original. Por eso se graba directamente.

## 15. Qué está probado y qué no

| Parte | Estado |
|---|---|
| Pasos 1, 2 y 6 | Ejecutados completos con el Pixel XL. El 1, también desde un ZIP nuevo en una carpeta con espacios y acentos. |
| Paso 4, preparar la imagen | Ejecutado, también desde cero con la descarga de Google. El resultado es **idéntico, byte a byte**, al arranque que usa hoy el teléfono. |
| Paso 5 | Ejecutado completo, con reinicio, sobre un teléfono **ya instalado**. |
| Lotes grandes | 62 archivos (47 fotos y 15 videos, el mayor de 2.7 GB) subieron completos con la pantalla apagada y sin abrir la app. **Sin probar:** un video de más de 4 GB. |
| Detección de lotes en Google Fotos | La app se saltó 6 de 14 archivos que llegaron en dos grupos y los vio al llegar otra foto. Desde entonces el lote pasa junto: 11 archivos, todos detectados en menos de 20 segundos. **Sin ver todavía:** que el recordatorio automático recupere un archivo saltado. |
| Hub, disco externo y red por cable | Ver [DOCK.md](DOCK.md). |
| Panel con los recursos de la PC | Ver [PANEL.md](PANEL.md). |
| Avisos por Telegram | Ver [AVISOS.md](AVISOS.md). |
| Borrado automático | Probado en el Pixel XL con archivos de prueba: borró solo los que estaban en la nube, y una imagen borrada así siguió en Google Fotos. **Aún no se ha visto** actuar por falta real de espacio. |
| Grabar el arranque con `4-root.ps1` | Hecho en un segundo Pixel XL, que ya venía desbloqueado y con otro Magisk. |
| Desbloquear con `3-desbloquear.ps1` | **Sin probar.** Los mismos comandos funcionaron en el montaje original. |
| Instalar desde cero ACC, Termux y Samba con el script | Hecho en ese segundo Pixel XL, recién restablecido. Termux falló la primera vez porque el aviso de Play Protect quedó detrás de la pantalla de bloqueo. Ya está corregido, pero **la corrección no se ha probado** en otra instalación nueva. |
| Cambio de IP | Al repetir el paso 5 con otra IP se conserva la clave. |
| Windows con datos viejos | Reproducido y corregido: antes, un minuto después seguía mostrando lo anterior; ahora `ESTADO.txt` cambia al instante y la lista en unos 10 segundos. La velocidad no cambió. |
| iPhone y iPad con la app Archivos | Con la corrección, un iPad dejó de mostrar "Solo lectura". Desde la PC se probó, con las mismas consultas que hace un equipo de Apple: crear, guardar, renombrar y leer. Una foto y un video de 148 MB enviados desde un iPad llegaron completos a Google Fotos, con cuota 0. **Sin comprobar todavía:** el mismo camino desde un iPhone. |
| Pixel (2016) pequeño, `sailfish` | **Sin probar.** |

Si algo falla en un teléfono nuevo, lo más probable es que sea en las filas sin probar. Los scripts se detienen antes de grabar si algo no cuadra.

Cómo funciona por dentro y por qué: [COMO-FUNCIONA.md](COMO-FUNCIONA.md).

## Fuentes

- Límites y tipos de almacenamiento: [ayuda de Google Fotos](https://support.google.com/photos/answer/6193313) y [almacenamiento](https://support.google.com/photos/answer/10100180). Google dice que un Pixel 5 o anterior tiene almacenamiento ilimitado, **sin detallar la calidad por modelo**.
- Detalle por modelo (prensa, 2019 a 2022): [9to5Google](https://9to5google.com/2021/05/25/google-pixel-photos-perks/), [Android Central](https://androidcentral.com/pixel-owners-will-have-unlimited-photo-backups-life). En el Pixel XL lo comprobamos: cuota 0 con foto y video 4K originales.
- [Imágenes de fábrica de Google](https://developers.google.com/android/images), [Magisk](https://github.com/topjohnwu/Magisk/releases/tag/v30.6), [ACC](https://github.com/VR-25/acc), [Termux en F-Droid](https://f-droid.org/packages/com.termux/)
