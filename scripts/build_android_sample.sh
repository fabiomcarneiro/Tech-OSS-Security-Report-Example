#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ANDROID_DIR="$ROOT_DIR/android-sample-app"
TOOLS_DIR="$ROOT_DIR/.tools/android"
SDK_DIR="$TOOLS_DIR/sdk"
GRADLE_DIR="$TOOLS_DIR/gradle"
JDK_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
JDK_LINK="$TOOLS_DIR/jdk-home"
CACHE_DIR="$ROOT_DIR/.cache/android-build"

GRADLE_VERSION="${GRADLE_VERSION:-8.7}"
ANDROID_PLATFORM="${ANDROID_PLATFORM:-34}"
ANDROID_BUILD_TOOLS="${ANDROID_BUILD_TOOLS:-34.0.0}"
ANDROID_CMDLINE_TOOLS_VERSION="${ANDROID_CMDLINE_TOOLS_VERSION:-13114758}"

mkdir -p "$TOOLS_DIR" "$SDK_DIR" "$GRADLE_DIR" "$CACHE_DIR/gradle" "$CACHE_DIR/tmp"

if [[ ! -x "$JDK_HOME/bin/java" ]]; then
  echo "Missing JDK at: $JDK_HOME"
  exit 1
fi

rm -f "$JDK_LINK"
ln -s "$JDK_HOME" "$JDK_LINK"

if [[ ! -x "$GRADLE_DIR/gradle-$GRADLE_VERSION/bin/gradle" ]]; then
  echo "Downloading Gradle $GRADLE_VERSION..."
  curl -fL "https://services.gradle.org/distributions/gradle-$GRADLE_VERSION-bin.zip" \
    -o "$GRADLE_DIR/gradle-$GRADLE_VERSION-bin.zip"
  unzip -o "$GRADLE_DIR/gradle-$GRADLE_VERSION-bin.zip" -d "$GRADLE_DIR" >/dev/null
fi

if [[ ! -x "$SDK_DIR/cmdline-tools/latest/bin/sdkmanager" ]]; then
  echo "Downloading Android command-line tools..."
  curl -fL "https://dl.google.com/android/repository/commandlinetools-mac-${ANDROID_CMDLINE_TOOLS_VERSION}_latest.zip" \
    -o "$TOOLS_DIR/cmdline-tools.zip"
  mkdir -p "$SDK_DIR/cmdline-tools"
  rm -rf "$SDK_DIR/cmdline-tools/latest"
  unzip -o "$TOOLS_DIR/cmdline-tools.zip" -d "$SDK_DIR/cmdline-tools" >/dev/null
  mv "$SDK_DIR/cmdline-tools/cmdline-tools" "$SDK_DIR/cmdline-tools/latest"
fi

export JAVA_HOME="$JDK_LINK"
export PATH="$JAVA_HOME/bin:$PATH"
export ANDROID_SDK_ROOT="$SDK_DIR"
export GRADLE_USER_HOME="$CACHE_DIR/gradle"
export TMPDIR="$CACHE_DIR/tmp"
SDKMANAGER="$SDK_DIR/cmdline-tools/latest/bin/sdkmanager"

need_sdk_packages=0
if [[ ! -x "$SDK_DIR/platform-tools/adb" ]]; then
  need_sdk_packages=1
fi
if [[ ! -d "$SDK_DIR/platforms/android-${ANDROID_PLATFORM}" ]]; then
  need_sdk_packages=1
fi
if [[ ! -d "$SDK_DIR/build-tools/${ANDROID_BUILD_TOOLS}" ]]; then
  need_sdk_packages=1
fi

if [[ $need_sdk_packages -eq 1 ]]; then
  set +o pipefail
  yes | "$SDKMANAGER" --sdk_root="$SDK_DIR" --licenses >/dev/null
  set -o pipefail

  "$SDKMANAGER" --sdk_root="$SDK_DIR" \
    "platform-tools" \
    "platforms;android-${ANDROID_PLATFORM}" \
    "build-tools;${ANDROID_BUILD_TOOLS}"
fi

"$GRADLE_DIR/gradle-$GRADLE_VERSION/bin/gradle" \
  -p "$ANDROID_DIR" \
  --no-daemon \
  assembleDebug

"$GRADLE_DIR/gradle-$GRADLE_VERSION/bin/gradle" \
  -p "$ANDROID_DIR" \
  --no-daemon \
  :app:dependencies \
  --write-locks >/dev/null

echo "Android build succeeded: android-sample-app/app/build/outputs/apk/debug/app-debug.apk"
