#!/bin/bash
# Crea panel.apk sin Android Studio. Herramientas portatiles en herramientas/android.
set -e
cd "$(dirname "$0")"
H=../../herramientas/android; J=$(echo $H/jdk/*/bin); B=$H/build-tools/android-14; P=$H/platform/android-10/android.jar
[ -f firma.jks ] || "$J/keytool" -genkeypair -keystore firma.jks -storepass panelpixel -alias panel -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Panel" 2>/dev/null
rm -rf salida; mkdir -p salida/clases
$B/aapt2.exe compile --dir res -o salida/res.zip
$B/aapt2.exe link -o salida/base.apk -I $P --manifest AndroidManifest.xml salida/res.zip
"$J/javac" -nowarn -source 8 -target 8 -bootclasspath $P -d salida/clases src/pixel/panel/Panel.java 2>&1 | grep -v -i '^warning\|^nota\|^note' || true
"$J/java" -cp $B/lib/d8.jar com.android.tools.r8.D8 --min-api 27 --lib $P --output salida $(find salida/clases -name '*.class')
( cd salida && "../$J/jar" uf base.apk classes.dex )
$B/zipalign.exe -f 4 salida/base.apk salida/alineada.apk
"$J/java" -jar $B/lib/apksigner.jar sign --ks firma.jks --ks-pass pass:panelpixel --out panel.apk salida/alineada.apk
"$J/java" -jar $B/lib/apksigner.jar verify --min-sdk-version 27 panel.apk && rm -rf salida panel.apk.idsig && ls -l panel.apk
