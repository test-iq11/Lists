#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -f android/gradlew ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  flutter create --no-pub --platforms=android --project-name exam_lists --org com.school --android-language kotlin "$tmp/exam_lists"
  rm -rf android
  cp -a "$tmp/exam_lists/android" android
fi
activity=android/app/src/main/kotlin/com/school/exam_lists/MainActivity.kt
mkdir -p "$(dirname "$activity")"
cp tool/MainActivity.kt "$activity"
cp tool/StudioPlatformView.kt "$(dirname "$activity")/"
python3 - <<'PY'
from pathlib import Path
p=Path('android/app/src/main/AndroidManifest.xml')
s=p.read_text()
s=s.replace('android:label="exam_lists"','android:label="قوائمي"')
if 'android:allowBackup=' not in s:
    s=s.replace('<application','<application android:allowBackup="false"',1)
p.write_text(s)
PY
chmod +x android/gradlew

cp -R tool/icons/* android/app/src/main/res/
