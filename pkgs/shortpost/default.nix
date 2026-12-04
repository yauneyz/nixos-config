{ lib
, stdenv
, autoPatchelfHook
, makeWrapper
, ffmpeg
, xdg-utils
, releaseHost ? "desktop"
}:

let
  releaseFile = ./releases + "/${releaseHost}.nix";
  available = builtins.pathExists releaseFile;
  release = if available then import releaseFile else { version = "unavailable"; };
in
stdenv.mkDerivation {
  pname = "shortpost";
  inherit (release) version;

  src = if available then builtins.fetchurl { inherit (release) url sha256; } else null;
  dontUnpack = true;
  nativeBuildInputs = [ autoPatchelfHook makeWrapper ];
  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = if available then ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/shortpost"
    wrapProgram "$out/bin/shortpost" --prefix PATH : "${lib.makeBinPath [ ffmpeg xdg-utils ]}"
    runHook postInstall
  '' else ''
    mkdir -p "$out"
  '';

  passthru.releaseAvailable = available;
  meta = {
    description = "Upload rendered Shorts to YouTube and the TikTok inbox";
    mainProgram = "shortpost";
    platforms = [ "x86_64-linux" ];
    broken = !available;
  };
}
