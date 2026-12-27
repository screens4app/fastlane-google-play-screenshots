#!/bin/bash
# Runs inside the container, see ../upload.sh.
set -e
ONLY_VALIDATE=false
if [ "$MODE" = validate ]; then ONLY_VALIDATE=true; fi
# --sync_image_upload leaves alone the files that are in the store already.
timeout 1200 fastlane supply --package_name "$PACKAGE_NAME" --json_key /key.json --metadata_path /in/android \
  --skip_upload_apk --skip_upload_aab --skip_upload_metadata --skip_upload_changelogs --skip_upload_images \
  --sync_image_upload --validate_only "$ONLY_VALIDATE" < /dev/null
if [ "$MODE" = upload ]; then
  echo "In Google Play now:"
  timeout 300 ruby /in/scripts/states.rb
fi
