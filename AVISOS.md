# Opcional: avisos por Telegram

**No los necesitas para que el buzón funcione.** Primero termina el [README](README.md). Con esto, el Pixel te escribe por Telegram cuando algo falla, cuando se arregla, y una vez al día con un resumen.

Solo envía: no abre puertos ni obedece órdenes del chat. Los mensajes **no llevan fotos ni nombres de archivos**. Va aparte del buzón: si falla, el respaldo sigue.

## 1. De qué avisa

| Avisa si | Cuánto espera |
|---|---|
| Falta el disco externo (solo si lo instalaste) o no llega corriente | 3 minutos |
| Batería en 20 % o menos; 45 °C o más | 2 y 3 minutos |
| Carpeta de red cerrada; limitador de carga (ACC) detenido | 5 y 10 minutos |
| El buzón se detuvo (`ESTADO.txt` no cambia) | 20 minutos |
| Archivos con más de 6 horas sin subir, o sobre el límite de Google | En la siguiente revisión |
| Copias incompletas; menos de 10 GB libres | 10 minutos |
| No se puede consultar qué está en la nube | 30 minutos |
| El borrado automático da error | En la siguiente revisión |
| El teléfono se reinició | 5 minutos después de encender |
| Un servidor de tu red no responde (opcional, sección 4) | 3 revisiones seguidas, unos 4 minutos |

Llega un mensaje al empezar el problema y otro al resolverse. **A las 21:00 llega el resumen:** sin sonido si todo va bien, con sonido y la lista si hay problemas.

> **Si un día no llega el resumen, revisa el teléfono.** Apagado o sin Internet no puede avisar.

## 2. Crea tu bot

1. En Telegram, busca **@BotFather**, el que tiene la marca de verificado.
2. Envíale `/newbot`. Te pide un nombre y un usuario que termine en `bot`.
3. Te da una **clave** parecida a `123456789:AAAA…`. Déjala a la mano para el paso siguiente.

Usa un bot **solo para el Pixel**.

> ⚠️ **Quien tenga esa clave controla tu bot.** No la pegues en un chat, ni en una IA, ni en una captura de pantalla. Si se te escapa, envía `/revoke` a @BotFather y sigue "Cambiar la clave", abajo.

## 3. Instalación

Con el teléfono conectado a la PC, **en tu propia ventana de PowerShell**:

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\9-avisos-opcional.ps1
```

1. Pega la clave y presiona Enter. **No se ve al pegarla: es normal.**
2. El script muestra un número. Abre tu bot en Telegram, presiona **Iniciar** y envíale ese número. Así reconoce tu chat y no el de otra persona.
3. Te llegan dos mensajes: uno de prueba y el primer resumen.

✅ **Correcto si termina en:** `Avisos listos.`

La clave se guarda solo en el teléfono, en un archivo que únicamente lee root. En la PC no queda copia. Si repites el paso, se conserva.

## 4. Vigilar un servidor de tu red (opcional)

Si tienes un servidor o NAS encendido siempre, el Pixel puede avisarte si desaparece de la red:

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\9-avisos-opcional.ps1 -Servidor 192.168.1.10 -Nombre casa -Puerto 80
```

- `-Nombre` y `-Puerto` son opcionales. El puerto es el de alguna página web del servidor: se prueba si no contesta el ping.
- Si tampoco responde el router, no avisa: el problema es la red, no el servidor.
- Solo mira si está en la red, no si sus programas funcionan.
- Los datos quedan en `/data/adb/pixel-buzon/servidor.ip`. Para dejar de vigilarlo, borra ese archivo como root.

## 5. Uso diario

**Callarlos** (con `rm` en lugar de `touch` vuelven):

```powershell
"touch /data/adb/pixel-buzon/no-avisos`n#" | .\herramientas\platform-tools\adb.exe shell su
```

**Pedir un resumen ahora:**

```powershell
"/data/adb/magisk/busybox sh /data/adb/pixel-buzon/avisos.sh resumen`n#" | .\herramientas\platform-tools\adb.exe shell su
```

**Cambiar la clave.** La anterior se conserva si la nueva no funciona:

```powershell
powershell -ExecutionPolicy Bypass -File .\replicar\9-avisos-opcional.ps1 -CambiarClave
```

**Quitarlos del todo:**

```powershell
"pkill -f service.d/pixel-avisos.sh; pkill -f pixel-buzon/avisos.sh; rm /data/adb/service.d/pixel-avisos.sh /data/adb/pixel-buzon/avisos.sh /data/adb/pixel-buzon/telegram.conf`n#" | .\herramientas\platform-tools\adb.exe shell su
```

Después puedes borrar el bot con `/deletebot` en @BotFather.

## 6. Problemas

| Qué pasa | Qué hacer |
|---|---|
| "Telegram no acepta esa clave" | Cópiala completa de @BotFather, con los números y los dos puntos |
| "No llego el numero en 5 minutos" | Revisa que le escribas a **tu** bot y envía solo el número. Repite el paso |
| "Otro programa ya usa ese bot" | Crea otro bot solo para el Pixel |
| Dejaron de llegar | Mira `/data/adb/pixel-buzon/avisos.log`. Si dice `codigo 401`, la clave cambió. Si dice `codigo 403`, bloqueaste el bot |
| Avisa que el buzón está detenido o que falta algo | Ejecuta `6-comprobar.ps1` |

Si tu Internet no resuelve nombres, lo intenta otra vez con el DNS cifrado de Cloudflare (`1.1.1.1`), solo para estos mensajes.

## 7. Qué está probado y qué no

| Parte | Estado |
|---|---|
| Avisos y resumen | En uso diario en un Pixel XL desde el 23 de diciembre de 2026. Probados con fallas reales: sin corriente, sin disco, carpeta cerrada, buzón detenido y reinicio |
| Batería baja, calor, archivos atrasados y errores | Con datos falsos |
| Servidor que no responde | Sí, ocultándolo al teléfono |
| `9-avisos-opcional.ps1` | Ejecutado en un teléfono que **ya tenía los avisos**. La clave rechazada también se probó. **Sin probar:** crear la configuración desde cero con un bot nuevo |
