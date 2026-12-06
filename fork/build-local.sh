#!/usr/bin/env bash
# Local build of the Vulkan APK, the same steps as .github/workflows/build-vulkan-apk.yml.
# Builds one APK per F16 setting given (default: both), on the same checkout.
#
#   ./fork/build-local.sh              # f16off-true and f16off-false
#   ./fork/build-local.sh true         # only GGML_VK_DISABLE_F16=1
#
# Needs: Linux x86_64 (or WSL2), Node 22 + yarn, JDK 17, Android SDK in
# $ANDROID_HOME with NDK 27.3.13750724, git, g++, patch.
# APKs land in fork/out/. Log: fork/out/build-<sha>.log
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [ $# -gt 0 ]; then VARIANTS=("$@"); else VARIANTS=(true false); fi
SHA="$(git rev-parse --short HEAD)"
OUT="$ROOT/fork/out"
mkdir -p "$OUT"
LOG="$OUT/build-$SHA.log"
exec > >(tee -a "$LOG") 2>&1

missing=()
for tool in node yarn java g++ git patch unzip; do command -v "$tool" >/dev/null || missing+=("$tool"); done
if [ ${#missing[@]} -gt 0 ]; then
  echo "Missing: ${missing[*]}. Run ./fork/setup-build-env.sh, then: source ~/.local/pocketpal-build/env.sh"
  exit 1
fi
: "${ANDROID_HOME:?ANDROID_HOME is not set (source ~/.local/pocketpal-build/env.sh)}"
NDK="$ANDROID_HOME/ndk/27.3.13750724"
[ -d "$NDK" ] || { echo "NDK missing: $NDK (sdkmanager --install 'ndk;27.3.13750724')"; exit 1; }

export ORG_GRADLE_PROJECT_rnllamaBuildFromSource=true
export ORG_GRADLE_PROJECT_reactNativeArchitectures=arm64-v8a
export ORG_GRADLE_PROJECT_rnllamaVariants=rnllama,rnllama_v8,rnllama_v8_2_dotprod_i8mm,rnllama_v8_2_dotprod_i8mm_vulkan
export RNLLAMA_SKIP_POSTINSTALL=1
export PLUS_STORE_GATE=false
# Metro's babel transform of phonemize/dist/en-g2p.cjs (4.3 MB) needs more than
# the ~2 GB default V8 heap; fewer workers keep the total within laptop RAM.
export NODE_OPTIONS="--max-old-space-size=${PP_NODE_HEAP_MB:-4096}"
export ORG_GRADLE_PROJECT_metroMaxWorkers="${PP_METRO_WORKERS:-2}"
mem_gb=$(awk '/MemTotal/{print int($2/1048576)}' /proc/meminfo)
echo "== RAM ${mem_gb} GB, Node heap ${PP_NODE_HEAP_MB:-4096} MB, Metro workers ${PP_METRO_WORKERS:-2}"

echo "== $(date -Is) build $SHA, variants: ${VARIANTS[*]}"
yarn install --frozen-lockfile

# setup-vulkan.sh patches node_modules once; a second run would fail on the patch.
if [ -f node_modules/llama.rn/vulkan-generated/features.txt ]; then
  echo "== Vulkan backend already in node_modules, skipping setup"
else
  ./fork/setup-vulkan.sh
fi
echo "== Shader features ON: $(tr '\n' ' ' < node_modules/llama.rn/vulkan-generated/features.txt)(empty = all OFF)"

# Placeholders like CI, only if no real config exists.
if [ ! -f android/app/google-services.json ]; then
  cat > android/app/google-services.json << 'JSON'
{"project_info":{"project_number":"000000000000","project_id":"dummy-project-for-ci","storage_bucket":"dummy-project-for-ci.appspot.com"},
 "client":[{"client_info":{"mobilesdk_app_id":"1:000000000000:android:0000000000000000","android_client_info":{"package_name":"com.pocketpalai.vulkan"}},"api_key":[{"current_key":"dummy-api-key-for-ci-builds"}]}]}
JSON
fi
if [ ! -f .env ]; then
  cat > .env << 'ENV'
FIREBASE_FUNCTIONS_URL=https://dummy-firebase-url.com
SUPABASE_URL=https://dummy-supabase-url.supabase.co
SUPABASE_ANON_KEY=dummy-anon-key-for-ci-builds
PALSHUB_API_BASE_URL=https://dummy-palshub-api.com
APP_URL=pocketpal://app
ENABLE_PALSHUB_INTEGRATION=true
ENABLE_AUTHENTICATION=true
ENABLE_OFFLINE_MODE=true
GOOGLE_IOS_CLIENT_ID=dummy-ios-client-id.apps.googleusercontent.com
GOOGLE_WEB_CLIENT_ID=dummy-web-client-id.apps.googleusercontent.com
ENV
fi

for F16OFF in "${VARIANTS[@]}"; do
  echo "== $(date -Is) assembleProdRelease vkDisableF16=$F16OFF"
  (cd android && ./gradlew assembleProdRelease --console=plain "-PvkDisableF16=$F16OFF")
  APK="$(ls android/app/build/outputs/apk/prod/release/*.apk | head -1)"
  unzip -l "$APK" > "$OUT/apk-contents.txt"
  grep -E 'lib/.*rnllama' "$OUT/apk-contents.txt"
  grep -q 'librnllama_v8_2_dotprod_i8mm_vulkan.so' "$OUT/apk-contents.txt" || { echo "Vulkan lib missing in $APK"; exit 1; }
  BC="$(grep -rl "VK_DISABLE_F16" android/app/build/generated/source/buildConfig 2>/dev/null | grep -i release | head -1 || true)"
  if [ -z "$BC" ]; then echo "WARN: BuildConfig.java not found, F16 flag unchecked"
  elif ! grep -q "VK_DISABLE_F16 = $F16OFF" "$BC"; then echo "BuildConfig does not say VK_DISABLE_F16 = $F16OFF: $BC"; exit 1; fi
  DEST="$OUT/pocketpal-vulkan-$SHA-f16off-$F16OFF.apk"
  cp "$APK" "$DEST"
  echo "== APK: $DEST ($(du -h "$DEST" | cut -f1)) sha256 $(sha256sum "$DEST" | cut -c1-16)"
done
echo "== $(date -Is) done"
