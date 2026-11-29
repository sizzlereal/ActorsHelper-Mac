#!/bin/zsh
# Builds the Release app and wraps it in "Install Actor’s Helper.scptd", a
# script bundle that opens in Script Editor: the actor clicks Run and the
# app is copied into Applications without the quarantine flag. Output:
# build/Installer/Actors-Helper-Installer.zip
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

xcodebuild -project ActorsHelper.xcodeproj -scheme ActorsHelper -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath build/DerivedData -allowProvisioningUpdates -quiet build
app=build/DerivedData/Build/Products/Release/ActorsHelper.app
codesign --verify --deep --strict "$app"

out=build/Installer
bundle="$out/Install Actor’s Helper.scptd"
rm -rf "$bundle" "$out/Actors-Helper-Installer.zip" && mkdir -p "$out"
osacompile -o "$bundle" "Installer/Install Actor's Helper.applescript"
ditto "$app" "$bundle/Contents/Resources/Actor’s Helper.app"
ditto -c -k --keepParent "$bundle" "$out/Actors-Helper-Installer.zip"
version=$(defaults read "$PWD/$app/Contents/Info" CFBundleShortVersionString)
echo "Actor’s Helper $version installer: $out/Actors-Helper-Installer.zip ($(du -h "$out/Actors-Helper-Installer.zip" | cut -f1))"
