# Opcional: panel con los recursos de tu PC

**No lo necesitas para que el buzón funcione.** Primero termina el [README](README.md) y comprueba que todo suba. Esto aprovecha la pantalla del Pixel mientras respalda.

Con la PC encendida, el teléfono muestra a pantalla completa:

- **Procesador y gráfica:** temperatura con su historial, uso, potencia y velocidad.
- **Memoria, video, disco C y red.**
- **Botones:** volumen, silenciar el micrófono y seis programas de la PC que tú eliges.
- La hora y la temperatura del propio Pixel.

Se abre solo al iniciar sesión en Windows y se cierra al apagar la PC. Va aparte del buzón: si falla, el respaldo sigue.

## 1. Qué necesitas

- El buzón instalado y `6-comprobar.ps1` con `Todo correcto.`
- **Windows de 64 bits**, con la PC y el teléfono en la misma red. La red debe empezar con `192.168.` y estar marcada como **privada** en Windows.
- **[MSI Afterburner](https://www.msi.com/Landing/afterburner/graphics-cards) abierto.** De ahí salen las temperaturas, el uso, la velocidad y la potencia. Sirve aunque tu tarjeta no sea MSI. En sus ajustes, activa que se inicie con Windows. Descárgalo solo de la página de MSI.
- La carpeta del proyecto en su **lugar definitivo**: el programa se queda ahí. Si la mueves, repite la instalación.

## 2. Instalación

Con el teléfono conectado por USB y también al Wi-Fi, en una ventana **normal**, no de administrador:

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\8-panel-opcional.ps1
```

- Windows pide permiso de administrador **una vez**, para una regla del firewall y para la tarea que lo abre al iniciar sesión.
- Si Play Protect pregunta en el teléfono, elige **Instalar de todas formas**.

✅ **Correcto si termina en:** `Panel listo.` El panel aparece en el teléfono en menos de un minuto.

Después, **reserva en tu router la IP de la PC y la del teléfono**. Si alguna cambia, o si pasas el teléfono a red por cable, repite este paso: no borra nada.

## 3. Cómo se usa

| Quiero | Cómo |
|---|---|
| Cambiar el volumen | Toca o desliza la línea, o usa `−` y `+` |
| Silenciar el sonido | Toca el número del volumen |
| Silenciar el micrófono | Su botón. Silencia **todos** los micrófonos de la PC y, al activarlos, repone el volumen que tenían |
| Abrir un programa | Toca su botón |
| Cambiar un programa | Mantén presionado el botón y elige otro |
| Cerrar el panel | Clic derecho en su icono, junto al reloj de Windows → **Salir del panel** |

El diseño está en `panel\pc\panel.html` y se cambia sin compilar nada: basta cerrar y abrir la app **Panel** en el teléfono.

## 4. Seguridad

- **Solo acepta las IP del teléfono** (firewall y `permitidas.txt`) y exige una clave de 48 caracteres que se crea en tu PC. **No compartas `panel\pc\clave.txt`.**
- La clave viaja sin cifrar por tu red local. Úsalo solo en una red de confianza y **nunca abras el puerto 8770 en el router**.
- El teléfono solo puede abrir programas de la lista de aplicaciones de Windows, nunca un comando.
- **No abras `PanelPixel.exe` como administrador:** lo que se abra desde el teléfono heredaría esos permisos.
- El Pixel no tiene PIN: cualquiera que lo toque puede usar los botones.

## 5. Calor y pantalla

- El teléfono cierra el panel si la batería llega a **43 °C** y no lo abre hasta que baje de 40 °C. En nuestro Pixel XL se mantuvo entre 36 y 38 °C con el panel abierto varias horas.
- La pantalla es AMOLED y **se puede marcar con imágenes fijas**. El fondo es negro y todo se mueve unos píxeles cada minuto; ayuda, pero no lo evita por completo. Usa brillo bajo o automático.

## 6. Problemas

| Qué pasa | Qué hacer |
|---|---|
| Sale `--` en procesador y gráfica | Abre MSI Afterburner |
| Solo falta una cifra | Actívala en Afterburner → configuración → **Monitoreo**. Algunas PC no la ofrecen |
| Los datos son de otra gráfica | El panel usa la que Afterburner llama `GPU1` |
| La memoria de video no muestra el total | Solo se conoce con gráficas NVIDIA |
| No te escuchan después de silenciar | Con audífonos Bluetooth, silenciar pone su volumen en 0 y a veces no volvía. Está corregido: si instalaste una versión anterior del panel, actualiza el proyecto, cierra el panel, borra `panel\pc\PanelPixel.exe` y repite el paso 8. Si pasa de todos modos, revisa el volumen del micrófono en Configuración → Sistema → Sonido |
| "El programa no abre" | Mira `panel\pc\panel.log`. Si tienes activo el **Control inteligente de aplicaciones** de Windows 11, puede bloquearlo porque no está firmado. **No recomendamos desactivarlo por esto:** es una protección de toda la PC, y según la versión de Windows quizá no se pueda volver a activar. En ese caso, quédate sin el panel |
| "El telefono no llega a esta PC" | Misma red, sin Wi-Fi de invitados ni VPN. Si tu antivirus tiene firewall propio, permite `PanelPixel.exe` en la red local |
| "La red no esta como privada" | Configuración → Red e Internet → propiedades de tu red → **Red privada**. Solo en la red de tu casa |
| No se abre después de un tiempo | Repite el paso 8: casi siempre cambió una IP |

**Apagarlo por un tiempo** (para volver a activarlo, repite el paso 8):

```powershell
"touch /data/adb/pixel-panel/apagado`n#" | .\herramientas\platform-tools\adb.exe shell su
```

**Quitarlo del todo.** Primero cierra el panel desde su icono. Con el teléfono conectado:

```powershell
"touch /data/adb/pixel-panel/apagado; sleep 10; pm uninstall pixel.panel; rm -r /data/adb/pixel-panel; rm /data/adb/service.d/pixel-panel.sh`n#" | .\herramientas\platform-tools\adb.exe shell su
```

Y en una ventana de PowerShell **como administrador**:

```powershell
Unregister-ScheduledTask -TaskName 'Panel Pixel' -Confirm:$false
Remove-NetFirewallRule -DisplayName 'Panel Pixel'
```

## 7. Cómo funciona

| Parte | Qué hace |
|---|---|
| `panel\pc\PanelPixel.cs` | Programa de Windows, sin dependencias. El paso 8 lo compila en tu PC con el compilador que ya trae Windows. Lee la memoria compartida de Afterburner y sirve la página en el puerto 8770 |
| `panel\pc\panel.html` | El diseño |
| `panel\app\panel.apk` | App que muestra la página a pantalla completa. Su código está en `panel\app\src`. SHA-256: `c21fc214e53c2270b30efd71c773577a366263f73ce6a1c41f47d1bbeb185bce` |
| `panel\telefono\vigilar.sh` | En el teléfono, pregunta a la PC cada 5 segundos: si responde, abre el panel; tras 3 fallas seguidas, lo cierra y apaga la pantalla |

**Para compilar la app tú mismo:** `panel/app/compilar.sh`, con Git Bash. Espera en `herramientas\android` el JDK 17 (`jdk`), las build-tools de Android 14 (`build-tools\android-14`) y la plataforma de Android 10 (`platform\android-10`), que no vienen aquí. Tu copia llevará otra firma: desinstala antes la app anterior.

## 8. Qué está probado y qué no

Probado con un Pixel XL, Windows 11, un procesador Intel y una gráfica NVIDIA.

| Parte | Estado |
|---|---|
| Uso diario, encender y apagar la PC, reiniciar el teléfono | Sí |
| Cierre por calor | Sí, con temperaturas simuladas |
| `8-panel-opcional.ps1` | Ejecutado sobre un equipo **ya instalado**: compila, revisa y vuelve a abrir el panel. **Sin probar desde cero:** crear la regla del firewall y la tarea, e instalar la app |
| PC con una sola gráfica, o con AMD | **Sin probar.** Puede faltar alguna cifra |
| Suspender la PC, teléfono en vertical, Pixel pequeño (`sailfish`) | **Sin probar** |
