#!/usr/bin/env bash
# Emulatorda sübut: tətbiqin prosesi öldürüləndən sonra da xatırlatma gəlir.
set -u
P=az.gunum.app
mkdir -p emulator
adb install -r -g build/app/outputs/flutter-apk/app-debug.apk || exit 1
adb logcat -c
adb shell am start -W -n $P/.MainActivity
for _ in $(seq 60); do adb logcat -d | grep -q GUNUM_READY && break; sleep 2; done
adb logcat -d | grep -E 'flutter|AndroidRuntime' > emulator/log.txt
grep -q GUNUM_READY emulator/log.txt || { echo "Test bitmədi"; tail -60 emulator/log.txt; exit 1; }
adb exec-out screencap -p > emulator/1-app.png
adb shell dumpsys notification --noredact | grep -q 'Bildirişlər aktivdir' && echo "OK dərhal təsdiq bildirişi" || { echo "FAIL təsdiq bildirişi"; exit 1; }
adb shell dumpsys alarm | grep -A3 $P | head -40 > emulator/alarms.txt
adb shell input keyevent HOME
sleep 3
adb shell am kill $P
sleep 2
if adb shell pidof $P; then echo "FAIL proses hələ işləyir"; exit 1; fi
echo "OK proses öldürülüb"
adb shell input keyevent POWER
for i in $(seq 60); do
  if adb shell dumpsys notification --noredact | grep -q 'EMULATOR XATIRLATMASI'; then
    echo "OK xatırlatma gəldi (${i}x5 san)"
    sleep 2
    adb shell dumpsys notification --noredact | grep -q 'EMULATOR VERDISI' && echo "OK vərdiş xatırlatması gəldi" || { echo "FAIL vərdiş"; exit 1; }
    adb shell input keyevent WAKEUP; adb shell wm dismiss-keyguard; sleep 1
    adb shell cmd statusbar expand-notifications; sleep 2
    adb exec-out screencap -p > emulator/2-notifications.png
    exit 0
  fi
  sleep 5
done
echo "FAIL xatırlatma gəlmədi"; adb shell dumpsys alarm | grep -B2 -A6 $P | head -80
exit 1
