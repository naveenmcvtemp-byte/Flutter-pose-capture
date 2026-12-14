#!/usr/bin/env bash
# Install the release APK on the emulator, open it, wait, and report whether it
# is still running. Crash text is posted as a GitHub annotation (readable via the API).
set -u
APK=build/app/outputs/flutter-apk/app-release.apk
PKG=com.posecapture.pose_capture

encode() { sed 's/%/%25/g; s/\r//g' | awk 'BEGIN{ORS="%0A"}{print}'; }

adb install -r -g "$APK" || { echo "::error title=Emulator install failed::adb install failed"; exit 1; }
adb logcat -c
adb shell am start -W -n "$PKG/.MainActivity"
sleep 30

pid=$(adb shell pidof "$PKG" | tr -d '\r')
adb logcat -d > logcat.txt
adb logcat -d -b crash > crash.txt

echo "=== crash buffer ==="; cat crash.txt
echo "=== app log lines ==="
grep -E "AndroidRuntime|FATAL|Abort message|E flutter|flutter :|PoseEngine|CameraPipeline|pose_native|$PKG" logcat.txt | tail -150

if [ -z "$pid" ] || [ -s crash.txt ]; then
  msg=$( (echo "pid='$pid'"
          head -80 crash.txt
          echo '--- log ---'
          grep -E "AndroidRuntime|FATAL|Abort message|DEBUG|libc|E flutter|PoseEngine|CameraPipeline" logcat.txt | head -80) | encode)
  echo "::error title=App crashed on emulator::$msg"
  exit 1
fi

msg=$( (echo "still running, pid=$pid"
        adb logcat -d -s CameraPipeline:I PoseEngine:W flutter:E | grep -vE "^\s*(at |-----)|\tat " | grep -E "camera started|frame=|unavailable|Could not|failed|flutter" | head -30) | encode)
echo "::notice title=App running on emulator::$msg"
