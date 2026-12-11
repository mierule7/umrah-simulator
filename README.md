# Umrah Simulator

A step-by-step Umrah practice app for people who do not speak Arabic: ihram, tawaf, sa’i and tahallul, with 2D animation, counters and prayers with meanings.

> For learning only, mainly following the Shafi’i school. Content still needs review by a qualified ustaz.

## Folders
- `www/index.html`: the whole simulator (open it in any browser)
- `android/`: minimal WebView wrapper for the test APK
- `build-apk.sh`: builds a test APK on Ubuntu or WSL

## Build
    sudo apt install aapt apksigner zipalign dalvik-exchange android-sdk-platform-23 default-jdk-headless
    ./build-apk.sh

This is a test build, not a Play Store build.

## Next
- [ ] Ustaz review
- [ ] App icon
- [ ] Saved progress and Back button support
- [ ] More languages and audio
- [ ] Store builds for Android and iOS
