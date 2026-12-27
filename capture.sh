#!/bin/bash
# Takes the Google Play screenshots of the sample app: every screen in every language, in an emulator of its own.
# Usage: ./capture.sh [folder]   Files are named <language>-<screen>.png; the folder is out/<device> by default.
#   DEVICE   phone (default), tablet-7 or tablet-10
#   PORT     port of the emulator, 5580 by default: an even number. Give each run its own to take several devices at once.
# Works on macOS, Linux and in Git Bash on Windows. The emulators you made in Android Studio are not touched.
set -euo pipefail
cd "$(dirname "$0")"
DEVICE=${DEVICE:-phone}
OUT=${1:-out/$DEVICE}
PORT=${PORT:-5580}
SCREENS="night week score bedtime"
LANGUAGES="en:en-US ru:ru-RU de:de-DE ja:ja-JP"
APP_ID=com.example.sleeptracker
APK=app/build/outputs/apk/debug/app-debug.apk
case $DEVICE in
  phone)     WIDTH=1280 HEIGHT=2856 DENSITY=480 ;; # the display of a Pixel Pro, 6.3"
  tablet-7)  WIDTH=1200 HEIGHT=1920 DENSITY=320 ;;
  tablet-10) WIDTH=1848 HEIGHT=2960 DENSITY=320 ;;
  *) echo "DEVICE is phone, tablet-7 or tablet-10, not $DEVICE"; exit 2 ;;
esac

# Where Android Studio puts the SDK on macOS, Linux and Windows.
SDK=${ANDROID_HOME:-}
if [ -z "$SDK" ]; then
  for folder in "$HOME/Library/Android/sdk" "$HOME/Android/Sdk" "$HOME/AppData/Local/Android/Sdk"; do
    if [ -d "$folder" ]; then SDK=$folder; break; fi
  done
fi
[ -d "$SDK/emulator" ] || { echo "No Android SDK with the emulator. Install it in Android Studio or set ANDROID_HOME"; exit 2; }
export ANDROID_HOME=$SDK
SERIAL=emulator-$PORT
# With several emulators at once adb sometimes cannot reach its own server. The command did not run then, so it is repeated.
adb() {
  local try code errors
  for try in 1 2 3 4 5; do
    code=0
    { errors=$("$SDK/platform-tools/adb" -s "$SERIAL" "$@" 2>&1 >&3 3>&-) || code=$?; } 3>&1
    case $errors in *"cannot connect to daemon"*) sleep 3 ;; *) break ;; esac
  done
  [ -z "$errors" ] || echo "$errors" >&2
  return $code
}
if adb get-state >/dev/null 2>&1; then echo "Port $PORT is taken by another emulator, set PORT"; exit 2; fi

# The newest system image on this computer for its processor.
case $(uname -m) in arm64|aarch64) ABI=arm64-v8a ;; *) ABI=x86_64 ;; esac
IMAGE=$(cd "$SDK" && ls -d system-images/android-[0-9]*/{google_apis,google_apis_playstore,default}/"$ABI" 2>/dev/null | sort -t- -k3 -V | tail -1 || true)
[ -n "$IMAGE" ] || { echo "No system image for $ABI. Add one in Android Studio: SDK Manager, SDK Platforms, Show Package Details"; exit 2; }

mkdir -p "$OUT"
WORK=$(mktemp -d)
EMULATOR=
finish() {
  if [ -n "$EMULATOR" ]; then
    adb emu kill >/dev/null 2>&1 || true
    for _ in $(seq 20); do kill -0 "$EMULATOR" 2>/dev/null || break; sleep 1; done
    kill "$EMULATOR" 2>/dev/null || true
  fi
  rm -rf "$WORK" 2>/dev/null || { sleep 3; rm -rf "$WORK"; }
}
trap finish EXIT

# The emulator is described in two files, so avdmanager is not needed.
AVD=$WORK
if command -v cygpath >/dev/null; then AVD=$(cygpath -m "$WORK"); fi
mkdir "$WORK/screenshots.avd"
printf 'avd.ini.encoding=UTF-8\npath=%s\n' "$AVD/screenshots.avd" > "$WORK/screenshots.ini"
cat > "$WORK/screenshots.avd/config.ini" <<END
abi.type=$ABI
avd.ini.encoding=UTF-8
disk.dataPartition.size=4G
hw.cpu.arch=${ABI%-v8a}
hw.cpu.ncore=4
hw.gpu.enabled=yes
hw.gpu.mode=auto
hw.initialOrientation=portrait
hw.keyboard=yes
hw.lcd.density=$DENSITY
hw.lcd.height=$HEIGHT
hw.lcd.width=$WIDTH
hw.mainKeys=no
hw.ramSize=4096
image.sysdir.1=$IMAGE/
END

echo "Starting the emulator: $WIDTH x $HEIGHT, $IMAGE"
ANDROID_AVD_HOME=$AVD "$SDK/emulator/emulator" -avd screenshots -port "$PORT" \
  -no-window -no-audio -no-boot-anim -no-snapshot > "$OUT/emulator.log" 2>&1 &
EMULATOR=$!

# The app is built while the emulator starts.
echo "Building the app"
./gradlew -q :app:assembleDebug

for attempt in $(seq 120); do
  [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break
  if [ "$attempt" = 120 ] || ! kill -0 "$EMULATOR" 2>/dev/null; then echo "The emulator did not start:"; tail -20 "$OUT/emulator.log"; exit 1; fi
  sleep 2
done
rm "$OUT/emulator.log" 2>/dev/null || true
adb install -r "$APK" >/dev/null

# No animations to wait for.
for scale in window_animation_scale transition_animation_scale animator_duration_scale; do adb shell settings put global $scale 0; done
# The cutout and the round corners of a real Pixel. Without them the clock stands where a device frame cuts it off.
# Older system images do not have this profile: the captures are then as on a plain screen.
if [ "$DEVICE" = phone ]; then
  for part in android.internal android.systemui; do
    adb shell cmd overlay enable --user 0 com.$part.emulation.pixel_9_pro >/dev/null 2>&1 || true
  done
  sleep 3
fi

# The real connections show through the demo mode of the status bar, so they are turned off.
adb shell cmd connectivity airplane-mode enable
adb shell svc wifi disable
# Right after the start the system can miss the permission for the demo mode, so ask until it is there.
for _ in $(seq 20); do
  adb shell settings put global sysui_demo_allowed 0
  adb shell settings put global sysui_demo_allowed 1
  sleep 1
  adb shell dumpsys activity service com.android.systemui/.SystemUIService DemoModeController 2>/dev/null | grep isDemoModeAllowed=true >/dev/null && break
done
demo() { echo "am broadcast -a com.android.systemui.demo -e command $* >/dev/null"; }
# 9:41, a full battery, no notifications. No Wi-Fi icon: Android 16 sometimes draws it twice.
STATUS_BAR=$(
  demo enter
  demo clock -e hhmm 0941
  demo battery -e level 100 -e plugged false
  demo network -e airplane hide
  demo network -e wifi hide
  demo notifications -e visible false
)

for language in $LANGUAGES; do
  code=${language%%:*}
  adb shell cmd locale set-app-locales "$APP_ID" --user 0 --locales "${language##*:}"
  for screen in $SCREENS; do
    # -S stops the app first, so that it opens on the new screen. The app reads the screen from the intent.
    adb shell am start -S -W -n "$APP_ID/.MainActivity" --es screen "$screen" >/dev/null
    adb shell "$STATUS_BAR" # again every time: the system sometimes puts its own icons back
    sleep 1
    adb exec-out screencap -p > "$OUT/$code-$screen.png"
    echo "$OUT/$code-$screen.png"
  done
done
