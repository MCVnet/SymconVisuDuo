#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
sdk=${ANDROID_HOME:-"$HOME/.svd-android"}
export JAVA_HOME=${JAVA_HOME:-"$sdk/amazon-corretto-17.jdk/Contents/Home"}
export PATH="$JAVA_HOME/bin:$PATH"
bt="$sdk/build-tools/35.0.0"
jar="$sdk/platforms/android-35/android.jar"
[[ -d "$bt" ]] || bt="$sdk/android-15"
[[ -f "$jar" ]] || jar="$sdk/android-35/android.jar"
mkdir -p ../dist
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
"$bt/aapt2" compile --dir res -o "$out/resources.zip"
"$bt/aapt2" link -I "$jar" --manifest AndroidManifest.xml -o "$out/base.apk" "$out/resources.zip"
javac --release 8 -encoding UTF-8 -classpath "$jar" -d "$out/classes" src/*.java
(cd "$out/classes" && jar cf "$out/code.jar" .)
"$bt/d8" --min-api 26 --lib "$jar" --output "$out" "$out/code.jar"
(cd "$out" && zip -q base.apk classes.dex)
"$bt/zipalign" -f 4 "$out/base.apk" "$out/aligned.apk"
dir="$HOME/.symconvisuduo"
umask 077
mkdir -p "$dir"
if [[ ! -f "$dir/tablet.p12" ]]; then
    openssl rand -hex 32 > "$dir/password"
    keytool -genkeypair -keystore "$dir/tablet.p12" -storepass:file "$dir/password" -alias tablet -keyalg RSA -keysize 3072 -validity 12000 -dname "CN=Matthias Vogel"
fi
apk=../dist/SymconVisuDuo-Tablet-1.0.apk
"$bt/apksigner" sign --ks "$dir/tablet.p12" --ks-pass "file:$dir/password" --out "$apk" "$out/aligned.apk"
"$bt/apksigner" verify --verbose "$apk"
"$bt/aapt" dump badging "$apk" | head -n 6 || true
