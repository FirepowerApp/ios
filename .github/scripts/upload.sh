#!/usr/bin/env bash
# Sign an archive with cloud-managed certificates and upload it to TestFlight.
# Usage: upload.sh <archive.tgz> <expected bundle id> <internal only: true|false>
set -euo pipefail
tgz=$1 bundle=$2 internal_only=$3

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
tar -xzf "$tgz" -C "$work"

# The archive was built from branch code, so check what it really is before signing.
got=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$work"/app.xcarchive/Products/Applications/*.app/Info.plist)
[ "$got" = "$bundle" ] || { echo "::error::archive is $got, expected $bundle"; exit 1; }

: "${ASC_KEY_ID:?secret not set}" "${ASC_ISSUER_ID:?secret not set}" "${ASC_KEY_P8:?secret not set}"
printf '%s\n' "$ASC_KEY_P8" > "$work/key.p8"

cat > "$work/export.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>89T7Q7LS36</string>
  <key>signingStyle</key><string>automatic</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>testFlightInternalTestingOnly</key><${internal_only}/>
</dict>
</plist>
EOF

xcodebuild -exportArchive -archivePath "$work/app.xcarchive" \
  -exportOptionsPlist "$work/export.plist" -exportPath "$work/export" -allowProvisioningUpdates \
  -authenticationKeyPath "$work/key.p8" -authenticationKeyID "$ASC_KEY_ID" \
  -authenticationKeyIssuerID "$ASC_ISSUER_ID"
