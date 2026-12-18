# Source this file: source scripts/android_env.sh
# Prefer the isolated SDK installed for this fork, without changing your shell config.
TRUSTTUNNEL_BUILD_HOME="${TRUSTTUNNEL_BUILD_HOME:-$HOME/.local/share/trusttunnel-build}"
if [ -d "$TRUSTTUNNEL_BUILD_HOME/flutter/bin" ]; then
  export PATH="$TRUSTTUNNEL_BUILD_HOME/flutter/bin:$PATH"
fi
if [ -z "${JAVA_HOME:-}" ] && [ -d /opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home ]; then
  export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
fi
if [ -n "${JAVA_HOME:-}" ]; then export PATH="$JAVA_HOME/bin:$PATH"; fi
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
