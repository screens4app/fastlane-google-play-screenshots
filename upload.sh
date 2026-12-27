#!/bin/bash
# Uploads screenshots to the store listing in Google Play with fastlane, in Docker.
#   ./upload.sh --check <set>...      checks the files against the rules of the store; needs no key and sends nothing
#   ./upload.sh --validate <set>...   sends the files and asks Google Play to check them, but publishes nothing
#   ./upload.sh <set>...              REPLACES the screenshots in the store listing
# <set> is <device>=<ZIP or folder>, the device is phone, tablet-7 or tablet-10: phone=out/phone.zip tablet-10=out/tablet.zip
# A ZIP or a folder without a device is for the phone. It holds a folder per language: en/01.png, en/02.png, de/01.png, ...
# For --validate and the upload:
#   PACKAGE_NAME   application id of the app in Play Console
#   PLAY_KEY       path of the service account key, a JSON file (README.md says how to get it)
#   TRACK          a track that has a release of the app: production (default), beta, alpha or internal
set -euo pipefail
MODE=upload
case ${1:-} in --check|--validate) MODE=${1#--}; shift ;; esac
[ $# -gt 0 ] || { sed -n '2,7p' "$0"; exit 2; }
if [ "$MODE" != check ]; then
  : "${PACKAGE_NAME:?Set PACKAGE_NAME to the application id of the app}"
  : "${PLAY_KEY:?Set PLAY_KEY to the path of the service account key}"
  [ -f "$PLAY_KEY" ] || { echo "No key file: $PLAY_KEY"; exit 2; }
fi

# Docker takes absolute paths. In Git Bash on Windows they have to be Windows paths, and paths inside the container stay as they are.
export MSYS_NO_PATHCONV=1
absolute() {
  local path; path=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
  if command -v cygpath >/dev/null; then cygpath -m "$path"; else echo "$path"; fi
}

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/android"
for set in "$@"; do
  case $set in
    phone=*)     type=phoneScreenshots ;;
    tablet-7=*)  type=sevenInchScreenshots ;;
    tablet-10=*) type=tenInchScreenshots ;;
    *)           type=phoneScreenshots; set=phone=$set ;;
  esac
  source=${set#*=}
  [ -e "$source" ] || { echo "No such file or folder: $source"; exit 2; }
  rm -rf "$WORK/export"; mkdir "$WORK/export"
  if [ -d "$source" ]; then cp -R "$source/." "$WORK/export"; else unzip -q "$source" -d "$WORK/export"; fi
  for folder in "$WORK"/export/*/; do
    [ -d "$folder" ] || { echo "No language folders in $source"; exit 2; }
    name=$(basename "$folder")
    # Google Play names most languages with a region: en is en-US there.
    case $name in
      en) store=en-US ;; es) store=es-ES ;; ja) store=ja-JP ;; ko) store=ko-KR ;; zh-Hans) store=zh-CN ;; zh-Hant) store=zh-TW ;;
      cs) store=cs-CZ ;; da) store=da-DK ;; el) store=el-GR ;; he) store=iw-IL ;; hi) store=hi-IN ;; sv) store=sv-SE ;; nb|no) store=no-NO ;;
      de|fi|fr|hu|it|nl|pl|ru|tr) store=$name-$(echo "$name" | tr '[:lower:]' '[:upper:]') ;;
      *) store=$name ;;
    esac
    images=$WORK/android/$store/images/$type
    [ ! -e "$images" ] || { echo "Two sets for $store $type"; exit 2; }
    mkdir -p "$images"
    cp -R "$folder/." "$images"
  done
done

HERE=$(absolute "$(dirname "$0")/fastlane")
docker build -q -t google-play-screenshots-fastlane "$HERE" >/dev/null
RUN=(docker run --rm -v "$(absolute "$WORK/android"):/in/android:ro" -v "$HERE:/in/scripts:ro")
"${RUN[@]}" google-play-screenshots-fastlane ruby /in/scripts/check.rb
[ "$MODE" = check ] || "${RUN[@]}" -v "$(absolute "$PLAY_KEY"):/key.json:ro" -e MODE="$MODE" -e PACKAGE_NAME="$PACKAGE_NAME" \
  -e SUPPLY_TRACK="${TRACK:-production}" google-play-screenshots-fastlane bash /in/scripts/supply.sh
