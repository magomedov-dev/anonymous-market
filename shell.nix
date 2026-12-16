{ pkgs ? import <nixpkgs> {
    config = {
      allowUnfree = true;
      android_sdk.accept_license = true;
    };
  }
}:
let
  android = pkgs.androidenv.composeAndroidPackages {
    platformVersions = [ "34" "35" "36" ];
    buildToolsVersions = [ "36.0.0" ];
    includeNDK = true;
    ndkVersions = [ "28.2.13676358" ];
    includeCmake = true;
    cmakeVersions = [ "3.22.1" ];
    includeSources = false;
    includeEmulator = false;
  };
in pkgs.mkShell {
  packages = with pkgs; [
    android.androidsdk android-tools jdk17 curl git unzip xz
    python3 nodejs patchelf cmake ninja pkg-config resvg aria2
  ];
  JAVA_HOME = "${pkgs.jdk17}";
  ANDROID_HOME = "${android.androidsdk}/libexec/android-sdk";
  ANDROID_SDK_ROOT = "${android.androidsdk}/libexec/android-sdk";
  ANDROID_SDK = "${android.androidsdk}/libexec/android-sdk";
  LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath [ pkgs.stdenv.cc.cc pkgs.zlib ];
  shellHook = ''
    export MARKET_ROOT="$(git rev-parse --show-toplevel)"
    export PUB_CACHE="$MARKET_ROOT/cache/pub"
    export GRADLE_USER_HOME="$MARKET_ROOT/cache/gradle"
    export ANDROID_USER_HOME="$MARKET_ROOT/cache/android"
    export XDG_CACHE_HOME="$MARKET_ROOT/cache/xdg"
    export TMPDIR="$MARKET_ROOT/cache/tmp"
    export FLUTTER_SUPPRESS_ANALYTICS=true
    export DART_SUPPRESS_ANALYTICS=true
    mkdir -p "$PUB_CACHE" "$GRADLE_USER_HOME" "$ANDROID_USER_HOME" "$XDG_CACHE_HOME" "$TMPDIR"
    export FLUTTER_ROOT="$MARKET_ROOT/tools/flutter-sdk/flutter"
    export PATH="$FLUTTER_ROOT/bin:$PATH"
    export GRADLE_OPTS="-Dorg.gradle.project.android.aapt2FromMavenOverride=$ANDROID_HOME/build-tools/36.0.0/aapt2 ''${GRADLE_OPTS:-}"
  '';
}
