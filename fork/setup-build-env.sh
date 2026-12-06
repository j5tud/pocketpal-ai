#!/usr/bin/env bash
# One-time build environment for fork/build-local.sh on Linux x86_64, no sudo.
# Installs into $PP_BUILD (default ~/.local/pocketpal-build), about 8 GB:
#   JDK 17 (Temurin), Node 22.21.0 + yarn 1.22.22, Android SDK with
#   platform-tools, platforms;android-37.0, build-tools;37.0.0,
#   ndk;27.3.13750724, cmake;3.22.1; GitHub CLI if missing (for publish-apks.sh)
# Writes $PP_BUILD/env.sh. Before each build: source ~/.local/pocketpal-build/env.sh
# Safe to run again: finished parts are skipped.
set -euo pipefail

PP_BUILD="${PP_BUILD:-$HOME/.local/pocketpal-build}"
NODE_VERSION=22.21.0
YARN_VERSION=1.22.22
GH_VERSION=2.89.0
CMDLINE_TOOLS=13114758
SDK_PACKAGES=("platform-tools" "platforms;android-37.0" "build-tools;37.0.0" "ndk;27.3.13750724" "cmake;3.22.1")

[ "$(uname -s)-$(uname -m)" = "Linux-x86_64" ] || { echo "Needs Linux x86_64 (the NDK shader compiler path is linux-x86_64)"; exit 1; }

missing=()
for tool in git curl unzip tar xz g++ patch make; do
  command -v "$tool" >/dev/null || missing+=("$tool")
done
if [ ${#missing[@]} -gt 0 ]; then
  echo "Missing system tools: ${missing[*]}"
  echo "Debian/Ubuntu: sudo apt install git curl unzip tar xz-utils g++ patch make"
  echo "Fedora:        sudo dnf install git curl unzip tar xz gcc-c++ patch make"
  echo "Arch:          sudo pacman -S git curl unzip tar xz gcc patch make"
  exit 1
fi

free_gb=$(df -Pk "$(dirname "$PP_BUILD")" 2>/dev/null | awk 'NR==2{print int($4/1048576)}' || echo 0)
echo "== Target $PP_BUILD, free there: ${free_gb} GB (needs ~8 GB, plus ~15 GB for the build itself)"
mkdir -p "$PP_BUILD"
cd "$PP_BUILD"

if [ ! -x jdk/bin/java ]; then
  echo "== JDK 17"
  curl -fL --progress-bar -o jdk.tar.gz "https://api.adoptium.net/v3/binary/latest/17/ga/linux/x64/jdk/hotspot/normal/eclipse"
  rm -rf jdk && mkdir jdk && tar -xzf jdk.tar.gz -C jdk --strip-components=1 && rm jdk.tar.gz
fi
jdk/bin/java -version 2>&1 | head -1

if [ ! -x node/bin/node ]; then
  echo "== Node $NODE_VERSION"
  curl -fL --progress-bar -o node.tar.xz "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-x64.tar.xz"
  rm -rf node && mkdir node && tar -xJf node.tar.xz -C node --strip-components=1 && rm node.tar.xz
fi
export PATH="$PP_BUILD/node/bin:$PATH"
# --prefix: a user npm prefix (~/.npmrc, NPM_CONFIG_PREFIX) would put yarn elsewhere.
[ -x node/bin/yarn ] || npm install -g --prefix "$PP_BUILD/node" "yarn@$YARN_VERSION"
[ -x node/bin/yarn ] || { echo "yarn did not land in $PP_BUILD/node/bin"; exit 1; }
echo "node $(node/bin/node --version), yarn $(node/bin/yarn --version)"

# GitHub CLI for fork/publish-apks.sh; skipped if gh is installed system-wide.
if ! command -v gh >/dev/null && [ ! -x gh/bin/gh ]; then
  echo "== GitHub CLI $GH_VERSION"
  curl -fL --progress-bar -o gh.tar.gz "https://github.com/cli/cli/releases/download/v$GH_VERSION/gh_${GH_VERSION}_linux_amd64.tar.gz"
  rm -rf gh && mkdir gh && tar -xzf gh.tar.gz -C gh --strip-components=1 && rm gh.tar.gz
fi

export JAVA_HOME="$PP_BUILD/jdk"
export ANDROID_HOME="$PP_BUILD/android-sdk"
SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
if [ ! -x "$SDKMANAGER" ]; then
  echo "== Android command-line tools"
  curl -fL --progress-bar -o cmdline-tools.zip "https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS}_latest.zip"
  rm -rf "$ANDROID_HOME/cmdline-tools" && mkdir -p "$ANDROID_HOME/cmdline-tools"
  unzip -q cmdline-tools.zip -d "$ANDROID_HOME/cmdline-tools" && mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest" && rm cmdline-tools.zip
fi

echo "== Android SDK packages (NDK is ~2 GB, this takes a while)"
yes | "$SDKMANAGER" --licenses > /dev/null || true
"$SDKMANAGER" --install "${SDK_PACKAGES[@]}"

cat > env.sh << ENV
# Source before building: source $PP_BUILD/env.sh
export JAVA_HOME="$PP_BUILD/jdk"
export ANDROID_HOME="$PP_BUILD/android-sdk"
export ANDROID_SDK_ROOT="\$ANDROID_HOME"
export PATH="$PP_BUILD/node/bin:$PP_BUILD/gh/bin:\$JAVA_HOME/bin:\$ANDROID_HOME/platform-tools:\$PATH"
ENV

echo "== Installed:"
"$SDKMANAGER" --list_installed 2>/dev/null | grep -E "ndk|build-tools|platforms|cmake|platform-tools" || true
"$ANDROID_HOME/ndk/27.3.13750724/shader-tools/linux-x86_64/glslc" --version | head -1
echo "== Done. Next: source $PP_BUILD/env.sh && ./fork/build-local.sh"
echo "   For publish-apks.sh once: gh auth login"
