#!/usr/bin/env bash
set -euo pipefail
root="$(git rev-parse --show-toplevel)"
cd "$root/app"
flutter pub get
flutter analyze
flutter test
flutter build apk --release
ls -lh build/app/outputs/flutter-apk/app-release.apk
