#!/bin/bash
# Prueba de arranque: abre una copia del .app como la vería otra Mac y falla si la app muere
# en los primeros segundos.
#
# Por qué: hasta la 1.5.0 la app buscaba sus recursos en la carpeta .build de la Mac que la
# compiló; acá arrancaba y en cualquier otra Mac moría al abrir. Los tests no lo ven porque
# corren con .build presente. Este script esconde los bundles de recursos de .build mientras
# la app corre.
#
# La copia usa otro CFBundleIdentifier: preferencias, sesión y respaldos propios, sin tocar la
# instancia del usuario.
#
# Alcance: prueba la app firmada ad-hoc (sin hardened runtime ni Developer ID). Un fallo propio
# de la firma de distribución no se ve acá; para eso está `spctl` en release_notarize.sh y la
# prueba manual del DMG notarizado.
#
# Uso: scripts/smoke_launch.sh [ruta/GNote++.app] [segundos]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="${1:-$ROOT/.build/GNote++.app}"
# Con barra final, `cp -R` de BSD copia el contenido y no la carpeta .app.
APP="${APP%/}"
SECONDS_ALIVE="${2:-8}"
SMOKE_ID="cl.jcubillos.gnotepp.smoke"
CONFIGS="debug release"

if [ ! -x "$APP/Contents/MacOS/NppMacPOC" ]; then
  echo "==> ERROR: no hay ejecutable en $APP (¿corriste scripts/make_app_bundle.sh?)" >&2
  exit 1
fi

bundle_path() { echo "$ROOT/.build/arm64-apple-macosx/$1/NppMacPOC_NppMacPOC.bundle"; }

# Devuelve un bundle escondido a su lugar; si mientras tanto se creó otro (un build en paralelo),
# no lo pisa y avisa.
restore_bundle() {
  local bundle="$1"
  [ -e "$bundle.smoke-hidden" ] || return 0
  if [ -e "$bundle" ]; then
    echo "==> AVISO: quedó $bundle.smoke-hidden (ya existe $bundle); borrarlo a mano" >&2
  else
    mv "$bundle.smoke-hidden" "$bundle"
  fi
}

# Una corrida anterior cortada con SIGKILL pudo dejar bundles escondidos.
for config in $CONFIGS; do restore_bundle "$(bundle_path "$config")"; done

WORK="$(mktemp -d "${TMPDIR:-/tmp}/gnotepp-smoke.XXXXXX")"
HIDDEN=()
PID=""

cleanup() {
  # Sin -e: un paso que falle no debe impedir restaurar el resto.
  set +e
  if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
    kill "$PID" 2>/dev/null
    wait "$PID" 2>/dev/null
  fi
  for bundle in ${HIDDEN[@]+"${HIDDEN[@]}"}; do restore_bundle "$bundle"; done
  defaults delete "$SMOKE_ID" >/dev/null 2>&1
  rm -rf "$WORK" \
    "$HOME/Library/Application Support/GNote++/$SMOKE_ID" \
    "$HOME/Library/Caches/$SMOKE_ID" \
    "$HOME/Library/WebKit/$SMOKE_ID" \
    "$HOME/Library/HTTPStorages/$SMOKE_ID" \
    "$HOME/Library/HTTPStorages/$SMOKE_ID.binarycookies" \
    "$HOME/Library/Saved Application State/$SMOKE_ID.savedState"
}
trap cleanup EXIT
# Interrumpido: salir ya (cleanup corre por EXIT) en vez de seguir con el loop y reportar un
# crash que no fue.
trap 'exit 130' INT
trap 'exit 143' TERM

cp -R "$APP" "$WORK/"
COPY="$WORK/$(basename "$APP")"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $SMOKE_ID" "$COPY/Contents/Info.plist"
codesign --force --deep --sign - "$COPY" >/dev/null

for config in $CONFIGS; do
  bundle="$(bundle_path "$config")"
  if [ -e "$bundle" ]; then
    HIDDEN+=("$bundle")
    mv "$bundle" "$bundle.smoke-hidden"
  fi
done

LOG="$WORK/launch.log"
"$COPY/Contents/MacOS/NppMacPOC" >"$LOG" 2>&1 &
PID=$!

for _ in $(seq 1 "$SECONDS_ALIVE"); do
  sleep 1
  if ! kill -0 "$PID" 2>/dev/null; then
    status=0
    wait "$PID" || status=$?
    PID=""
    echo "==> ERROR: la app terminó al arrancar (código $status). Salida:" >&2
    tail -n 40 "$LOG" >&2
    exit 1
  fi
done

echo "==> OK: la app sigue abierta tras ${SECONDS_ALIVE} s sin la carpeta de build"
