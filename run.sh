#!/usr/bin/env bash
# Ejecuta Herramientas Capilla.
#
# Uso:
#   ./run.sh                 # corre en escritorio Linux (para probar en el PC)
#   ./run.sh android         # corre en el Android conectado/emulador (debug)
#   ./run.sh -d <id>         # dispositivo específico (ver: flutter devices)
#   ./run.sh test            # análisis estático + pruebas unitarias y de widgets
#   ./run.sh integration     # pruebas de integración (requiere dispositivo; idealmente en modo avión)
#   ./run.sh release         # instala y corre la versión release firmada en el dispositivo
#   ./run.sh apk             # genera APK release ofuscado (scripts/build_release.sh apk)
#   ./run.sh aab             # genera App Bundle release ofuscado para Play Store
#   ./run.sh emulator        # abre el primer emulador disponible y corre la app
set -euo pipefail
cd "$(dirname "$0")"

cmd="${1:-run}"

ensure_deps() {
  flutter pub get >/dev/null
}

first_android_device() {
  flutter devices --machine 2>/dev/null |
    python3 -c 'import json,sys
ds=[d for d in json.load(sys.stdin) if d.get("targetPlatform","").startswith("android")]
print(ds[0]["id"] if ds else "")'
}

pick_device() {
  local id
  id="$(first_android_device)"
  if [[ -z "$id" ]]; then
    echo "No hay dispositivo Android conectado ni emulador abierto." >&2
    echo "  - Conecta un teléfono con depuración USB, o" >&2
    echo "  - ejecuta: ./run.sh emulator" >&2
    exit 1
  fi
  echo "$id"
}

case "$cmd" in
  run|linux)
    ensure_deps
    flutter run -d linux
    ;;
  android)
    ensure_deps
    dev="$(pick_device)"
    flutter run -d "$dev"
    ;;
  -d)
    ensure_deps
    flutter run -d "${2:?Indica el id del dispositivo}"
    ;;
  test)
    ensure_deps
    dart format --output=none --set-exit-if-changed lib test integration_test || {
      echo "Hay archivos sin formatear: ejecuta 'dart format lib test integration_test'" >&2
      exit 1
    }
    flutter analyze
    flutter test
    ;;
  integration)
    ensure_deps
    dev="$(pick_device)"
    flutter test integration_test -d "$dev"
    ;;
  release)
    ensure_deps
    dev="$(pick_device)"
    flutter run --release -d "$dev"
    ;;
  apk)
    ensure_deps
    ./scripts/build_release.sh apk
    ;;
  aab)
    ensure_deps
    ./scripts/build_release.sh appbundle
    ;;
  emulator)
    ensure_deps
    emu="$(flutter emulators 2>/dev/null | awk -F'•' 'NR>1 && NF>1 {gsub(/ /,"",$1); print $1; exit}')"
    if [[ -z "$emu" ]]; then
      echo "No hay emuladores configurados. Crea uno en Android Studio (Device Manager)." >&2
      exit 1
    fi
    echo "Iniciando emulador $emu…"
    flutter emulators --launch "$emu"
    for _ in $(seq 1 60); do
      id="$(first_android_device)"
      [[ -n "$id" ]] && break
      sleep 2
    done
    [[ -n "${id:-}" ]] || { echo "El emulador no respondió a tiempo." >&2; exit 1; }
    flutter run -d "$id"
    ;;
  -h|--help|help)
    sed -n '2,12p' "$0"
    ;;
  *)
    echo "Comando desconocido: $cmd (usa ./run.sh help)" >&2
    exit 1
    ;;
esac
