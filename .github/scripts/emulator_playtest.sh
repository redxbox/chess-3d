#!/bin/bash
# Installs the debug APK on the emulator, starts it in playtest mode (the game
# drives itself with real touch events, see src/dev/playtest.gd), takes
# screenshots along the way and fails when a check fails or the app crashes.
set -u
APK="$1"
PKG=com.redxbox.chess3d
OUT=emulator-out
mkdir -p "$OUT"
adb wait-for-device
adb install -r -g "$APK" || exit 1
adb logcat -c
# A flag file in the app's own storage switches playtest mode on.
adb shell "run-as $PKG sh -c 'mkdir -p files && touch files/playtest.flag'"
adb shell am start -n "$PKG/com.godot.game.GodotApp" --esa command_line_params --playtest
result=""
for i in $(seq 1 90); do
  sleep 4
  if [ $((i % 8)) -eq 2 ]; then
    adb exec-out screencap -p > "$OUT/shot-$i.png" 2>/dev/null
  fi
  adb logcat -d -s godot:V > "$OUT/godot.log" 2>/dev/null
  if grep -q "PLAYTEST:" "$OUT/godot.log"; then
    result=$(grep "PLAYTEST:" "$OUT/godot.log" | tail -1)
    break
  fi
  if ! adb shell pidof "$PKG" >/dev/null; then
    echo "::error title=App stopped::the game is no longer running after $((i * 4)) s"
    break
  fi
done
adb logcat -d > "$OUT/full.log"
echo "----- game log -----"
grep -E "PASS|FAIL|PERF|PLAYTEST|SCRIPT ERROR|ERROR" "$OUT/godot.log" | head -80
grep -E "FATAL|AndroidRuntime|SIGSEGV" "$OUT/full.log" | head -20
# Small copies of the screenshots go into the log as base64 so they can be
# reviewed without downloading the artifact.
python3 - "$OUT" <<'PY' || true
import base64, glob, io, sys
try:
    from PIL import Image
except ImportError:
    sys.exit(0)
for path in sorted(glob.glob(sys.argv[1] + "/shot-*.png")):
    try:
        im = Image.open(path).convert("RGB")
        im.thumbnail((480, 480))
        buf = io.BytesIO()
        im.save(buf, "JPEG", quality=55)
        print("SHOT %s %s" % (path.split("/")[-1], base64.b64encode(buf.getvalue()).decode()))
    except Exception as e:
        print("SHOT-ERROR", path, e)
PY
echo "$result"
case "$result" in
  *"PLAYTEST: 0 failure"*) exit 0 ;;
  "") echo "::error title=No playtest result::the game never reported its result"; exit 1 ;;
  *) echo "::error title=Playtest failed::$result"; exit 1 ;;
esac
