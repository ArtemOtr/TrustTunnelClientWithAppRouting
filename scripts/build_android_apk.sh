#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/android_env.sh
if [ -z "${GPR_KEY:-}" ] && [ -f "$HOME/.config/trusttunnel-build/gpr-token" ]; then
  export GPR_KEY="$(cat "$HOME/.config/trusttunnel-build/gpr-token")"
fi
: "${GPR_KEY:?Set GPR_KEY to a GitHub classic PAT with read:packages. See docs/android-app-routing.ru.md}"
# Check the pinned package before spending time building. Never print the token.
python3 - <<'PY'
import base64, os, sys, urllib.request, urllib.error
url = ('https://maven.pkg.github.com/TrustTunnel/TrustTunnelClient/com/adguard/trusttunnel/'
       'trusttunnel-client-android/1.3.2-rc.3/trusttunnel-client-android-1.3.2-rc.3.pom')
credentials = base64.b64encode((os.environ.get('GPR_USER', '') + ':' + os.environ['GPR_KEY']).encode()).decode()
try:
    with urllib.request.urlopen(urllib.request.Request(url, headers={'Authorization': 'Basic ' + credentials}), timeout=30) as r:
        r.read()
except urllib.error.HTTPError as e:
    sys.exit(f'GitHub Packages: HTTP {e.code}. Use a classic PAT with read:packages; see docs/android-app-routing.ru.md.')
except urllib.error.URLError:
    sys.exit('Could not reach GitHub Packages. Check your internet connection.')
print('GitHub Packages access OK.')
PY
if ! grep -q '^signingConfigKeyStorePath=' android/local.properties 2>/dev/null; then
  echo 'Set up signing once: make aux-setup-android-signing (do NOT rerun if you already have a key).'
  exit 1
fi
flutter pub get
make gen ln
flutter analyze --no-pub
flutter test --no-pub test/feature/settings/app_routing
# Flutter generates android/gradlew on the first build when it is absent.
flutter build apk --release --no-pub \
  --build-name="${BUILD_NAME:-1.3.2}" --build-number="${BUILD_NUMBER:-1302001}"
android/gradlew -p test/android_app_routing test --console=plain
printf '\nAPK: build/app/outputs/flutter-apk/app-release.apk\n'
