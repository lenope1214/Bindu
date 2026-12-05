#!/usr/bin/env bash
# Bindu Google Play용 AAB 빌드 (macOS: Finder에서 더블클릭 또는 터미널 실행)
#
# 결과: 프로젝트 폴더에 Bindu.aab (업로드 키로 서명됨)
# Play 프로덕션까지: ./build_android.command upload "출시 노트" (키 ~/.appstoreconnect/play-key.json)
# 갤럭시에 직접 설치할 APK: ./build_android.command apk → Bindu.apk (버전 번호는 그대로)
# 빌드가 끝나면 export_presets.cfg의 version/code를 1 올려 둔다 (Play는 같은 번호를 다시 받지 않음).
# 업로드 키: keystore/bindu-upload.jks, 비밀번호: keystore/password.txt — 잃어버리면 Play Console에서 키 재설정 요청 필요. 꼭 백업.
set -euo pipefail
cd "$(dirname "$0")"

GODOT_BIN="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/keystore/bindu-upload.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="upload"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat keystore/password.txt)"

"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true
INSTALL=()
[[ -d android/build ]] || INSTALL=(--install-android-build-template)

if [[ "${1:-}" == apk ]]; then
  "$GODOT_BIN" --headless --path . ${INSTALL[@]+"${INSTALL[@]}"} --export-release "Android APK" "$PWD/Bindu.apk"
  [[ -f Bindu.apk ]] || { echo "빌드 실패: 위 로그를 확인해 주세요." >&2; exit 1; }
  echo "완료: $PWD/Bindu.apk — 설치: adb install -r Bindu.apk (또는 파일을 폰으로 옮겨 실행)"
  exit 0
fi

CODE="$(grep -m1 '^version/code=' export_presets.cfg | cut -d= -f2)"
echo "versionCode $CODE 빌드 중..."

mkdir -p build/android
# 게임 안 패치노트를 CHANGELOG.md에서 다시 만든다 (빌드에는 .md가 들어가지 않음)
"$GODOT_BIN" --headless --path . --script tools/gen_patch_notes.gd || true
"$GODOT_BIN" --headless --path . ${INSTALL[@]+"${INSTALL[@]}"} --export-release "Android" build/android/Bindu.aab

[[ -f build/android/Bindu.aab ]] || { echo "빌드 실패: 위 로그를 확인해 주세요." >&2; exit 1; }
mv -f build/android/Bindu.aab Bindu.aab
rm -rf build/android
sed -i '' "s/^version\/code=$CODE$/version\/code=$((CODE + 1))/" export_presets.cfg
echo "완료: $PWD/Bindu.aab (versionCode $CODE, $(du -h Bindu.aab | cut -f1))"
# ./build_android.command upload "출시 노트" → Play 프로덕션에 올림 (PLAY_TRACK=alpha면 비공개 테스트) (tools/play_upload.py)
if [[ "${1:-}" == upload ]]; then "${PLAY_PY:-python3}" tools/play_upload.py Bindu.aab "${2:-}"; fi
