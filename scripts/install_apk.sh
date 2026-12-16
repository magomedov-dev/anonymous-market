#!/usr/bin/env bash
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
apk="$root/app/build/app/outputs/flutter-apk/app-release.apk"
if [ ! -f "$apk" ]; then
  echo "APK не найден. Сначала соберите проект: scripts/build_apk.sh" >&2
  exit 1
fi
adb install -r "$apk"
