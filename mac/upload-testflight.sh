#!/bin/bash
# Runs on the Mac: signs an iPhone app and uploads it to App Store Connect (TestFlight).
# Needs a paid Apple developer account and an app entry in App Store Connect.
#
# Usage: upload-testflight.sh PROJECT.xcodeproj SCHEME
#   TEAM_ID    team ID of the account
#   KEY_ID     ID of an App Store Connect API key
#   ISSUER_ID  issuer ID of the key
#   KEY_FILE   absolute path of the AuthKey_….p8 file. Never put it into a repository.
#   BUILD      build number, higher than the last upload
#   DEST       "upload" (default), or "export" to only write the signed file to ./export
set -euo pipefail
[[ $# -eq 2 ]] || { echo "Usage: $0 PROJECT.xcodeproj SCHEME" >&2; exit 2; }
: "${TEAM_ID:?}" "${KEY_ID:?}" "${ISSUER_ID:?}" "${KEY_FILE:?}" "${BUILD:?}"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The archive is not signed: signing it here would need a registered iPhone. The export signs it.
xcodebuild archive -quiet -project "$1" -scheme "$2" -destination "generic/platform=iOS" \
    -archivePath "$work/app.xcarchive" DEVELOPMENT_TEAM="$TEAM_ID" CURRENT_PROJECT_VERSION="$BUILD" CODE_SIGNING_ALLOWED=NO
cat > "$work/export.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>${DEST:-upload}</string>
<key>signingStyle</key><string>automatic</string>
<key>teamID</key><string>$TEAM_ID</string>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$work/app.xcarchive" -exportPath "$PWD/export" \
    -exportOptionsPlist "$work/export.plist" -allowProvisioningUpdates \
    -authenticationKeyPath "$KEY_FILE" -authenticationKeyID "$KEY_ID" -authenticationKeyIssuerID "$ISSUER_ID"
