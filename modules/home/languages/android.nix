{
  pkgs,
  lib,
  userPaths,
  ...
}:
let
  inherit (userPaths) dataHome home;

  # The desktop keeps a mutable, Android Studio–managed SDK on its data disk (see storage.nix,
  # which points ANDROID_HOME there whenever dataHome differs from home). Every other host gets
  # this pinned, read-only SDK instead, so a fresh machine can build the Talysman Android apps
  # (apps/android in ~/development/snorlax) without a manual SDK Manager session.
  useNixSdk = dataHome == home;

  # Matches what apps/android builds against: compileSdk/targetSdk 36, AGP 8.7 (whose default
  # build-tools is 34.0.0), and the NDK pinned in apps/android/README.md for the engine's
  # cargo-ndk build. Gradle still fetches its own aapt2 from Maven; nix-ld (core/program.nix)
  # is what lets that binary run.
  ndkVersion = "27.2.12479018";
  android = pkgs.androidenv.composeAndroidPackages {
    platformVersions = [ "36" ];
    buildToolsVersions = [
      "34.0.0"
      "35.0.0"
      "36.0.0"
    ];
    includeNDK = true;
    ndkVersions = [ ndkVersion ];
    includeEmulator = false;
    includeSystemImages = false;
    includeSources = false;
  };
  sdkRoot = "${android.androidsdk}/libexec/android-sdk";
  sdkLink = "${home}/Android/Sdk";
in
lib.mkIf useNixSdk {
  # A stable path for apps/android/local.properties (sdk.dir=~/Android/Sdk) and Android Studio,
  # so neither has to be edited when the store path changes on an SDK bump.
  home.file."Android/Sdk".source = sdkRoot;

  home.sessionVariables = {
    ANDROID_HOME = sdkLink;
    ANDROID_SDK_ROOT = sdkLink;
    ANDROID_NDK_HOME = "${sdkLink}/ndk/${ndkVersion}";
  };
}
