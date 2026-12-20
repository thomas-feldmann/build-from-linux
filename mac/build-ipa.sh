#!/bin/bash
# Runs on the Mac: builds an iPhone app (.ipa) without a signature.
# iOS only starts signed apps. A tool such as Sideloadly or AltStore signs the file with your own Apple account.
#
# Usage: build-ipa.sh PROJECT.xcodeproj SCHEME OUTPUT.ipa
set -euo pipefail
[[ $# -eq 3 ]] || { echo "Usage: $0 PROJECT.xcodeproj SCHEME OUTPUT.ipa" >&2; exit 2; }
project=$1 scheme=$2
mkdir -p "$(dirname "$3")"
output="$(cd "$(dirname "$3")" && pwd)/$(basename "$3")"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xcodebuild build -quiet -project "$project" -scheme "$scheme" -configuration Release \
    -destination "generic/platform=iOS" -derivedDataPath "$work/derived" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""

# An .ipa is a ZIP file with the app in a folder called "Payload".
mkdir "$work/Payload"
cp -R "$work/derived/Build/Products/Release-iphoneos/"*.app "$work/Payload/"
rm -f "$output"
(cd "$work" && zip -qry "$output" Payload)
echo "$output"
