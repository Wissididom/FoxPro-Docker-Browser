#!/bin/bash
# Build-time only: creates the Wine prefix and installs every VFP runtime.
set -euo pipefail
export DISPLAY=:9

work=$(mktemp -d)
cp "$1"/* "$work"
cd "$work"
# Response file documented by VFPX: select all components and languages.
printf 'SELECT_RT=ABCDEFGH\r\nSELECTION=ABCDEFGHIJKL\r\n' > all.txt

Xvnc :9 -SecurityTypes None -localhost >/dev/null 2>&1 &
xvnc=$!
sleep 1

wineboot -i
# Most FoxPro forms use Arial. Without this Wine picks a font of a different
# width, which cuts off labels; Liberation has identical metrics.
for pair in "Arial=Liberation Sans" "Times New Roman=Liberation Serif" "Courier New=Liberation Mono"; do
  wine reg add 'HKCU\Software\Wine\Fonts\Replacements' /v "${pair%=*}" /d "${pair#*=}" /f
done
wineserver -w
for f in VFP5SP1RT.EXE VFP6SP5RT.EXE VFP7SP1RT.exe VFP8SP1RT.exe VFP9SP2RT.exe; do
  echo "Installing $f"
  timeout 120 wine "$f" /S /M=all.txt
  timeout 60 wineserver -w
done

# The installers do not report failures, so check for the files themselves.
for dll in vfp500 vfp6r vfp7r vfp8r vfp9r; do
  [ -n "$(find "$WINEPREFIX/drive_c" -iname "$dll.dll" -print -quit)" ] \
    || { echo "ERROR: $dll.dll was not installed" >&2; exit 1; }
done

kill "$xvnc"
cd / && rm -rf "$work"
# Wine only insists on owning the prefix directory itself. With world-writable
# contents, changing PUID at run time doesn't mean re-owning 700 MB of files.
chmod -R a+rwX "$WINEPREFIX"
