#!/bin/bash
# Usage: tests/smoke.sh [IMAGE]    (KEEP_PDFS=folder keeps the printed files)
# Starts a Visual FoxPro and a DOS program in the image and checks that they
# run and print. All cases run at the same time; takes about half a minute.
# shellcheck disable=SC2329  # functions are called through "check" and "trap"
set -uo pipefail

image=${1:-foxpro-browser}
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
id=foxpro-smoke-$$
failed=0

cleanup() {
  docker rm -f "$id-vfp" "$id-dos" "$id-web" >/dev/null 2>&1
  rm -rf "$work"
}
trap cleanup EXIT

start() { # name, docker options...
  local name=$1; shift
  mkdir -p "$work/$name/app" "$work/$name/prints"
  [ -d "$here/$name" ] && cp "$here/$name"/* "$work/$name/app/"
  docker run -d --name "$id-$name" -e PUID="$(id -u)" -e PGID="$(id -g)" \
    -v "$work/$name/app:/app" -v "$work/$name/prints:/prints" "$@" "$image" >/dev/null
}

check() { # description, command...
  local what=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok    $what"; else echo "FAIL  $what"; failed=1; fi
}

wait_for() { # seconds, command...
  local end=$((SECONDS + $1)); shift
  until "$@" >/dev/null 2>&1; do [ "$SECONDS" -lt "$end" ] || return 1; sleep 1; done
}

pdf_text() { # name, text: is the text in any of the PDFs?
  local pdf
  for pdf in "$work/$1/prints"/*.pdf; do
    grep -qF "$2" <<<"$(docker exec -i "$id-$1" pdftotext - - <"$pdf")" && return 0
  done
  return 1
}

pdf_count() { [ "$(find "$work/$1/prints" -name '*.pdf' | wc -l)" -ge "$2" ]; }
healthy() { docker exec "$id-web" curl -fsS http://127.0.0.1:8080/vnc.html; }
vnc_greeting() { docker exec "$id-web" bash -c 'exec 3<>/dev/tcp/127.0.0.1/5901; head -c 3 <&3 | grep -q RFB'; }

start vfp --network none -e APP=test.fxp -e LANG=de_DE.UTF-8
start dos --network none -e APP=run.bat
start web --network none -e PASSWORD=smoke

check "web page is served" wait_for 40 healthy
check "VNC server answers" wait_for 20 vnc_greeting
check "VFP program runs to its end" wait_for 60 grep -q "done" "$work/vfp/app/result.txt"
check "VFP sees one printer" grep -q "printers: 1" "$work/vfp/app/result.txt"
check "VFP reports no errors" bash -c "! grep -qE '^[0-9]+: ' '$work/vfp/app/result.txt'"
check "VFP prints two PDFs" wait_for 30 pdf_count vfp 2
check "VFP report contains the table data" pdf_text vfp "Käse"
check "VFP direct output is printed" pdf_text vfp "Direct output"
check "DOS program runs to its end" wait_for 40 grep -q "done" "$work/dos/app/RESULT.TXT" "$work/dos/app/result.txt"
check "DOS print job becomes a PDF" wait_for 40 pdf_count dos 1
check "DOS print job has both pages" bash -c \
  "[ \"\$(docker exec -i '$id-dos' pdfinfo - < '$work'/dos/prints/*.pdf | grep -c '^Pages: *2$')\" = 1 ]"

if [ -n "${KEEP_PDFS:-}" ]; then
  mkdir -p "$KEEP_PDFS"
  cp "$work"/*/prints/*.pdf "$KEEP_PDFS"/ 2>/dev/null
fi
if [ $failed = 1 ]; then
  for name in vfp dos web; do
    echo "--- $name"
    docker logs "$id-$name" 2>&1 | tail -30
    docker exec "$id-$name" cat /home/fox/cups/error.log 2>/dev/null | tail -20
    ls -l "$work/$name/app" "$work/$name/prints"
  done
  cat "$work/vfp/app/result.txt"
fi
exit $failed
