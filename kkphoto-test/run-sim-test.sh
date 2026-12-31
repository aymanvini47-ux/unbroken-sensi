#!/bin/bash
# KKPhotoUI iOS Simulator test: build host + dylib framework, launch, screenshot, verify.
set +e
cd "$(dirname "$0")"
OUT="$PWD/results-out"
rm -rf "$OUT" build
mkdir -p "$OUT" build/HostApp.app/Frameworks/KKPhotoUI.framework
LOG="$OUT/test.log"
exec > >(tee -a "$LOG") 2>&1
echo "=== KKPhotoUI simulator test $(date -u +%FT%TZ) ==="
xcodebuild -version
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
echo "SDK=$SDK"
TARGET="arm64-apple-ios16.0-simulator"
APP="$PWD/build/HostApp.app"
FW="$APP/Frameworks/KKPhotoUI.framework"
BUNDLE="com.kkphoto.testhost"
PASS=1
note_fail() { echo "FAIL: $1"; PASS=0; }

echo "--- build KKPhotoUI framework (source as-is, no SDK headers imported) ---"
clang -target "$TARGET" -isysroot "$SDK" -fobjc-arc -fblocks -O2 -Wno-everything \
  -dynamiclib -install_name @rpath/KKPhotoUI.framework/KKPhotoUI \
  -o "$FW/KKPhotoUI" KKPhotoUI.m \
  -framework Foundation -framework UIKit -framework Photos \
  -framework QuartzCore -framework CoreGraphics
[ $? -ne 0 ] && note_fail "KKPhotoUI framework build"
cat > "$FW/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>KKPhotoUI</string>
<key>CFBundleIdentifier</key><string>com.kkphoto.ui</string>
<key>CFBundleName</key><string>KKPhotoUI</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>16.0</string>
</dict></plist>
PLIST

echo "--- build host app ---"
clang -target "$TARGET" -isysroot "$SDK" -fobjc-arc -fblocks -O2 \
  -o "$APP/HostApp" Host/main.m \
  -F "$APP/Frameworks" -framework KKPhotoUI \
  -framework UIKit -framework Foundation -framework Photos \
  -Wl,-rpath,@executable_path/Frameworks
[ $? -ne 0 ] && note_fail "host build"
cp Host/Info.plist "$APP/Info.plist"
codesign --force --sign - "$FW" && codesign --force --sign - "$APP"
echo "--- otool host ---"; otool -L "$APP/HostApp"
echo "--- otool framework ---"; otool -L "$FW/KKPhotoUI"
ls -laR "$APP"

echo "--- pick simulator ---"
xcrun simctl list devices available
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)
cands=[]
for runtime,devs in d["devices"].items():
    if "iOS" not in runtime: continue
    for dev in devs:
        if dev.get("isAvailable") and "iPhone" in dev["name"]:
            cands.append((runtime,dev["name"],dev["udid"]))
cands.sort(reverse=True)
print(cands[0][2] if cands else "")
print(cands[0][1]+" "+cands[0][0] if cands else "none", file=sys.stderr)
')
echo "UDID=$UDID"
[ -z "$UDID" ] && note_fail "no iPhone simulator"
xcrun simctl boot "$UDID" 2>/dev/null
xcrun simctl bootstatus "$UDID" -b

echo "--- seed photos + grant permission ---"
python3 - <<'PY'
import struct, zlib
def png(path, rgb):
    w=h=240
    raw=b"".join(b"\x00"+bytes(rgb)*w for _ in range(h))
    def chunk(t,data):
        c=struct.pack(">I",len(data))+t+data
        return c+struct.pack(">I", zlib.crc32(t+data)&0xffffffff)
    data=(b"\x89PNG\r\n\x1a\n"
      +chunk(b"IHDR", struct.pack(">IIBBBBB",w,h,8,2,0,0,0))
      +chunk(b"IDAT", zlib.compress(raw))
      +chunk(b"IEND", b""))
    open(path,"wb").write(data)
png("/tmp/kkp-seed1.png",(198,241,109))
png("/tmp/kkp-seed2.png",(90,140,255))
png("/tmp/kkp-seed3.png",(255,159,104))
PY
xcrun simctl addmedia "$UDID" /tmp/kkp-seed1.png /tmp/kkp-seed2.png /tmp/kkp-seed3.png
xcrun simctl privacy "$UDID" grant photos "$BUNDLE" || true
xcrun simctl privacy "$UDID" grant photos-add "$BUNDLE" || true

echo "--- install + launch ---"
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null
xcrun simctl uninstall "$UDID" "$BUNDLE" 2>/dev/null
xcrun simctl install "$UDID" "$APP" || note_fail "install"
LAUNCH_OUT=$(xcrun simctl launch "$UDID" "$BUNDLE" 2>&1)
echo "launch: $LAUNCH_OUT"
PID=$(echo "$LAUNCH_OUT" | sed -n 's/.*: \([0-9][0-9]*\).*/\1/p' | tail -1)
echo "PID=$PID"
START=$(date +%s)
for T in 2 6 12; do
  NOW=$(date +%s); WAIT=$((START + T - NOW)); [ "$WAIT" -gt 0 ] && sleep "$WAIT"
  xcrun simctl io "$UDID" screenshot "$OUT/shot-${T}s.png" && echo "screenshot ${T}s ok"
  xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "kkphoto|testhost" && echo "alive-check ${T}s: listed" || echo "alive-check ${T}s: NOT listed"
done
ELAPSED=$(( $(date +%s) - START ))
echo "elapsed=${ELAPSED}s"
ALIVE=0
if [ -n "$PID" ]; then
  xcrun simctl spawn "$UDID" /bin/kill -0 "$PID" 2>/dev/null && ALIVE=1
fi
if xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -qi "testhost"; then ALIVE=1; fi
echo "ALIVE=$ALIVE after ${ELAPSED}s"
[ "$ALIVE" != "1" ] && note_fail "app not alive after ${ELAPSED}s"

echo "--- device log (KKP/HOST) ---"
xcrun simctl spawn "$UDID" log show --last 3m --style compact \
  --predicate 'eventMessage CONTAINS "[KKP]" OR eventMessage CONTAINS "[HOST]"' \
  > "$OUT/device-log.txt" 2>&1
cat "$OUT/device-log.txt"
grep -q "\[KKP\]" "$OUT/device-log.txt" || echo "WARN: no [KKP] log lines captured"

echo "--- crash reports ---"
find "$HOME/Library/Logs/DiagnosticReports" -name '*HostApp*' -mmin -10 2>/dev/null | head -5 | while read -r f; do
  echo "CRASH: $f"; cp "$f" "$OUT/" 2>/dev/null; head -n 60 "$f"
done

echo "--- screenshot pixel analysis ---"
python3 -m pip install --quiet --break-system-packages pillow 2>/dev/null || python3 -m pip install --quiet pillow 2>/dev/null
python3 - <<'PY' | tee "$OUT/pixels.json"
import json, os
try:
    from PIL import Image
except Exception as e:
    print(json.dumps({"error": str(e)})); raise SystemExit
out={}
for t in (2,6,12):
    p=f"results-out/shot-{t}s.png"
    if not os.path.exists(p):
        out[t]={"missing":True}; continue
    im=Image.open(p).convert("RGB")
    small=im.resize((im.width//4, im.height//4))
    px=list(small.getdata()); n=len(px)
    black=sum(1 for r,g,b in px if r<12 and g<12 and b<12)/n
    green=sum(1 for r,g,b in px if g>170 and r>110 and b<170)/n
    white=sum(1 for r,g,b in px if r>220 and g>220 and b>220)/n
    blue=sum(1 for r,g,b in px if b>90 and b>r+40 and g<110)/n
    card=sum(1 for r,g,b in px if 18<r<45 and 18<g<45 and 18<b<50)/n
    out[t]={"size":im.size,"black":round(black,4),"green":round(green,4),
            "white":round(white,4),"host_blue":round(blue,4),"card_gray":round(card,4)}
print(json.dumps(out, indent=1))
PY
python3 - <<'PY'
import json,sys
try:
    d=json.load(open("results-out/pixels.json"))
    s=d.get("12") or d.get(12) or {}
    ok = s.get("green",0)>0.0008 and s.get("white",0)>0.0008 and s.get("black",0)>0.25 and s.get("host_blue",1)<0.5
    print("PIXEL_PASS" if ok else "PIXEL_FAIL", s)
    sys.exit(0 if ok else 1)
except Exception as e:
    print("PIXEL_FAIL", e); sys.exit(1)
PY
[ $? -ne 0 ] && note_fail "12s screenshot does not show KKPhoto UI (green/white/not-black)"

echo "--- downscaled screenshots as base64 for retrieval ---"
for T in 2 6 12; do
  if [ -f "$OUT/shot-${T}s.png" ]; then
    sips -Z 390 -s format jpeg -s formatOptions 65 "$OUT/shot-${T}s.png" --out "$OUT/shot-${T}s.jpg" >/dev/null 2>&1
    base64 -i "$OUT/shot-${T}s.jpg" -o "$OUT/shot-${T}s.jpg.b64" 2>/dev/null || base64 "$OUT/shot-${T}s.jpg" > "$OUT/shot-${T}s.jpg.b64"
    ls -lh "$OUT/shot-${T}s.jpg" "$OUT/shot-${T}s.jpg.b64"
  fi
done

if [ "$PASS" = "1" ]; then RESULT="PASS"; else RESULT="FAIL"; fi
{
  echo "RESULT=$RESULT"
  echo "ALIVE=$ALIVE"
  echo "ELAPSED=${ELAPSED}s"
  echo "PID=$PID"
  echo "UDID=$UDID"
  date -u +%FT%TZ
} > "$OUT/RESULT.txt"
cat "$OUT/RESULT.txt"
echo "=== test done: $RESULT ==="
[ "$PASS" = "1" ]
