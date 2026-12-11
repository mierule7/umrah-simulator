#!/usr/bin/env bash
# Test build on Ubuntu or WSL. Needs: aapt apksigner zipalign dalvik-exchange android-sdk-platform-23 default-jdk-headless
set -euo pipefail
cd "$(dirname "$0")"
J=/usr/lib/android-sdk/platforms/android-23/android.jar
rm -rf build && mkdir -p build/obj
javac --release 8 -cp $J -d build/obj android/src/my/umrah/Main.java
dalvik-exchange --dex --min-sdk-version=24 --output=build/classes.dex build/obj
aapt package -f -M android/AndroidManifest.xml -A www -I $J -F build/raw.apk
(cd build && aapt add raw.apk classes.dex)
zipalign -f -p 4 build/raw.apk build/aligned.apk
[ -f test.jks ] || keytool -genkeypair -keystore test.jks -storepass android -keypass android -alias t -keyalg RSA -keysize 2048 -validity 10000 -dname CN=Test
apksigner sign --ks test.jks --ks-pass pass:android --out build/umrah-simulator-test.apk build/aligned.apk
echo "Built build/umrah-simulator-test.apk"
