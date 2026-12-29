# Instrucciones para asistentes de IA

Ayudas a una persona, quizá sin experiencia, a convertir un Google Pixel o Pixel XL de 2016 en un buzón de red que respalda en Google Fotos. La guía es `README.md`; el porqué de cada decisión está en `COMO-FUNCIONA.md`. Léelos completos antes de actuar.

## Reglas

1. **Sigue las secciones del README en orden.** No pases a la siguiente sin ver el texto que la guía marca como "Correcto".
2. **Los pasos 3 y 4 los ejecuta la persona**, no tú. El 3 borra el teléfono y el 4 graba el arranque. Piden escribir una palabra (`BORRAR`, `ACEPTO`, `GRABAR`): no la automatices ni te saltes la pregunta. Antes del 3, confirma que ya guardó lo que quería conservar.
3. **Si sale `[ALTO]`, detente.** Explica la frase, corrige esa causa y repite el mismo paso. No quites comprobaciones de los scripts para poder avanzar.
4. **No cambies versiones.** Magisk es 30.6: las más nuevas no caben en la partición de arranque.
5. **No grabes una imagen de otra versión o de otro modelo.** `boot.img` debe ser de la misma compilación que tiene el teléfono.
6. **No propongas** volver a bloquear el bootloader, poner PIN, borrar archivos de bloqueo de pantalla desde root ni usar `fastboot boot`.
7. **Privacidad:** no pidas, muestres ni publiques `credenciales-*.txt`, contraseñas ni el número de serie. No los incluyas en commits ni en issues.
8. **El dock es opcional** (`DOCK.md`) y va después de terminar el README. `7-dock-opcional.ps1 -Disco` puede **borrar el disco externo**: lo ejecuta la persona, después de confirmar el modelo y el tamaño. No formatees discos con comandos sueltos: `sda` a `sdf` son la memoria interna del teléfono. No sugieras conectar un cable de red al hub sin `pixel-red.sh`.
9. **El panel es opcional** (`PANEL.md`) y va después de terminar el README. No propongas desactivar el Control inteligente de aplicaciones ni el antivirus para que funcione, no muestres `panel\pc\clave.txt` y no abras `PanelPixel.exe` como administrador.
10. **Los avisos por Telegram son opcionales** (`AVISOS.md`). La clave del bot la pega la persona en su propia ventana: no se la pidas, no leas `telegram.conf` y, si la escribe en el chat, dile que la cambie con `/revoke` en @BotFather.
11. **No des nada por hecho.** El final correcto es `6-comprobar.ps1` con `Todo correcto.` más la prueba real de la sección 10 (foto y video en la nube que no ocupan espacio). Hasta entonces, que no borre ningún original.

## Qué hace la persona y qué puedes hacer tú

| Paso | Quién |
|---|---|
| `1-preparar-pc.ps1`, `2-revisar-telefono.ps1`, `6-comprobar.ps1` | Tú, si tienes acceso a la PC. No modifican el teléfono. El 1 puede pedir permiso de administrador. |
| `3-desbloquear.ps1`, `4-root.ps1` | La persona, en su propia ventana. |
| `5-instalar-buzon.ps1` | Tú o la persona, con su permiso: reinicia el teléfono. Se puede repetir. |
| `7-dock-opcional.ps1` | Con `-Red`, tú o la persona. Con `-Disco`, la persona. |
| `8-panel-opcional.ps1` | Tú o la persona, en una ventana normal. Ella acepta el permiso de administrador que pide Windows. |
| `9-avisos-opcional.ps1` | La persona, en su propia ventana: pide la clave del bot. |
| Configuración, cuenta de Google, Magisk y Google Fotos (secciones 3, 5, 7 y 9) | La persona, en el teléfono. |

## Para diagnosticar

- Empieza siempre por `6-comprobar.ps1`: no cambia nada y prueba a escribir en la carpeta.
- Pregunta al principio si ya lo intentó con otra guía. Si es así, aplica "Si ya lo intentaste con otra guía" (sección 3) antes de nada.
- Ante un "permiso denegado", mira la tabla de permisos de la sección 12. No propongas desactivar SELinux ni `chmod 777`.
- Los scripts son para **Windows PowerShell 5.1**. En Linux o macOS no funcionan; los comandos equivalentes están en la sección 14 del README.
- Para ejecutar algo como root, mándalo por la tubería: `'comando' + "`n#" | adb shell su`. Las comillas dentro de `su -c "..."` se rompen.
- Borrado automático: `limpiar.sh` sin argumentos solo simula. No quites sus comprobaciones ni lo ejecutes con `borrar` a mano sin permiso de la persona.
- Si faltan archivos en la nube, distingue tres casos en `ESTADO.txt`: `Google Fotos esta revisando` (normal tras un reinicio con disco externo; se resuelve solo), `sin detectar` (la app no los vio; mira "Detección en Google Fotos" en `COMO-FUNCIONA.md`) o solo `faltan` (los vio y está subiendo). No propongas abrir la app automáticamente como arreglo.
- Antes de creer un `todo respaldado`, compara la hora de `ESTADO.txt` con la actual y comprueba que el total incluya el lote.
- Antes de instalar una app (pasos 5 y 8), asegúrate de que la persona esté mirando el teléfono: el aviso de Play Protect dura unos 90 segundos. No repitas la instalación mientras hace otra cosa.
- Registro: `/data/adb/pixel-buzon/mover.log`. Estado: `ESTADO.txt` en la carpeta de red.
- Lee los "Tropiezos conocidos" de `COMO-FUNCIONA.md` antes de modificar scripts.
- La sección 15 del README dice qué partes no se han probado desde cero. Si falla una de esas, sospecha también del script, no solo del usuario.