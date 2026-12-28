#!/usr/bin/env bash
# PROVISORIO: a loja está instalada, mas o Android não a mostra a quem não declara
echo "PACOTES $(adb shell pm list packages | grep -E 'vending|android.gms$' | tr '\n' ' ')"
echo "SERVICOS $(adb shell dumpsys package com.google.android.gms | grep -m1 versionName)"
BT=$(ls -d $ANDROID_HOME/build-tools/* | sort -V | tail -1); PL=$(ls -d $ANDROID_HOME/platforms/android-* | sort -V | tail -1)
if ! adb shell pm list packages | grep -q com.android.vending; then
  mkdir -p /tmp/loja && cat > /tmp/loja/AndroidManifest.xml <<X
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.android.vending" android:versionCode="1" android:versionName="1.0-teste"><uses-sdk android:minSdkVersion="24" android:targetSdkVersion="31"/><application android:hasCode="false" android:label="Loja de teste"/></manifest>
X
  $BT/aapt2 link -o /tmp/loja/u.apk --manifest /tmp/loja/AndroidManifest.xml -I $PL/android.jar
  keytool -genkeypair -keystore /tmp/loja/k.jks -storepass teste123 -alias a -keyalg RSA -validity 100 -dname CN=teste 2>/dev/null
  $BT/zipalign -f 4 /tmp/loja/u.apk /tmp/loja/l.apk && $BT/apksigner sign --ks /tmp/loja/k.jks --ks-pass pass:teste123 /tmp/loja/l.apk
  echo "LOJA $(adb install /tmp/loja/l.apk 2>&1 | tail -1)"
fi
for v in antes depois; do
  adb uninstall br.julio1021.carteira >/dev/null 2>&1
  echo "INSTALA $v $(adb install $v.apk 2>&1 | tail -1)"
  adb logcat -c
  adb shell am start -n br.julio1021.carteira/.MainActivity >/dev/null
  for i in $(seq 1 100); do adb logcat -d | grep -q "TESTE resultado" && break; sleep 1; done
  sleep 1
  adb logcat -d | grep -E "GooglePlayServicesUtil|TESTE" | sed "s/^/$v | /" | cut -c1-520 | sort -u | head -12
done
exit 0
