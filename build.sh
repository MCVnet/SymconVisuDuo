#!/bin/zsh
# Baut SymconVisuDuo.app nach dist/.
#   ./build.sh             bauen
#   ./build.sh --install   bauen und nach /Applications kopieren
#   ./build.sh --dmg       bauen und als Installationsabbild verpacken
#   ./build.sh --debug     Debug-Version mit Testtreiber (dist-debug/)
#   ./build.sh --test      nur die Tests ausführen
# Zwischenstände liegen in ~/Library/Developer/SymconVisuDuo.
set -euo pipefail
here=${0:A:h}
name=SymconVisuDuo
scratch="$HOME/Library/Developer/$name/build"

# Den Command Line Tools fehlt das Makro-Plugin für SwiftUI aus dem SDK 27.
# Ohne vollständiges Xcode wird deshalb das SDK 26 verwendet.
if [[ -z "${SDKROOT:-}" && "$(xcode-select -p)" == *CommandLineTools* ]]; then
  sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk
  [[ -d "$sdk" ]] && export SDKROOT=${sdk:A}
fi

if [[ " $* " == *" --test "* ]]; then
  exec swift test --package-path "$here" --scratch-path "$scratch-test"
fi

config=release; out=dist
[[ " $* " == *" --debug "* ]] && { config=debug; out=dist-debug }
swift build -c $config --package-path "$here" --scratch-path "$scratch"

app="$here/$out/$name.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$scratch/$config/$name" "$app/Contents/MacOS/$name"
cp "$here/Resources/AppIcon.icns" "$app/Contents/Resources/"
cp "$here/Resources/Splash.png" "$app/Contents/Resources/"
sed "s/__BUILD__/$(date +%Y%m%d%H%M)/" "$here/Info.plist.in" > "$app/Contents/Info.plist"

# Mit eigenem Entwicklerzertifikat signieren, sonst ad hoc (reicht für den eigenen Mac).
identity=$(security find-identity -v -p codesigning | grep -m1 -oE '"(Apple Development|Developer ID Application): [^"]*"' | tr -d '"' || true)
xattr -cr "$app"
# Gehärtete Laufzeit und Zeitstempel braucht Apple für eine spätere Notarisierung.
signing=(--force)
[[ -n "$identity" ]] && signing+=(--options runtime --entitlements "$here/Entitlements.plist")
[[ "$identity" == "Developer ID"* && $config == release ]] && signing+=(--timestamp)
codesign "${signing[@]}" --sign "${identity:--}" "$app"
codesign --verify --strict "$app"
echo "Fertig: $app"

if [[ " $* " == *" --dmg "* ]]; then
  version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$app/Contents/Info.plist")
  dmg="$here/$out/$name-$version.dmg"
  stage=$(mktemp -d)
  ditto "$app" "$stage/$name.app"
  ln -s /Applications "$stage/Programme"
  hdiutil create -quiet -ov -volname "$name $version" -srcfolder "$stage" -format UDZO "$dmg"
  rm -rf "$stage"
  [[ -n "$identity" ]] && codesign --force --sign "$identity" "$dmg"
  echo "Abbild: $dmg"
fi

if [[ " $* " == *" --install "* ]]; then
  osascript -e "quit app \"$name\"" 2>/dev/null || true
  rm -rf "/Applications/$name.app"
  ditto "$app" "/Applications/$name.app"
  echo "Installiert: /Applications/$name.app"
fi
