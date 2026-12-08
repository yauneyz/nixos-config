# Open-source editors with on-device AI.
#
# Neither app takes an arbitrary model path, and neither reads the formats
# already under ~/Games/Models (faster-whisper CTranslate2, Kokoro .pth, GGUF
# LLMs). Each downloads its own weights from its settings and keeps them in
# its default location:
#
#   Concat    ~/.local/share/app.concat.editor/{whisper-models,tts-models,cutout-models}
#             whisper.cpp ggml, Parakeet, Kokoro/Chatterbox ONNX, cutout ONNX
#   Kdenlive  ~/.cache/whisper (openai-whisper .pt), ~/.local/share/kdenlive/sam2models,
#             Hugging Face cache for SeamlessM4T, plus a pip venv in
#             ~/.local/share/kdenlive/venv*
{
  pkgs,
  inputs,
  userPaths,
  ...
}:
let
  # Upstream's flake still pins Skia 0.153.3 while src/Cargo.lock moved to
  # skia-bindings 0.157.0. With a mismatched key, skia-bindings falls back to
  # compiling Skia from source, which the sandbox cannot do. Hand it the
  # prebuilt archive that matches the lockfile. Drop this once upstream's
  # flake.nix catches up (its skiaVersion matches Cargo.lock).
  skiaVersion = "0.157.0";
  skiaName = "skia-binaries-30669978c3f39a73e8a7-x86_64-unknown-linux-gnu-ganesh-gl-jpegd-jpege-pdf-vulkan.tar.gz";
  skiaBinaries = pkgs.linkFarm "skia-binaries" [
    {
      name = skiaName;
      path = pkgs.fetchurl {
        url = "https://github.com/rust-skia/skia-binaries/releases/download/${skiaVersion}/${skiaName}";
        hash = "sha256-bj28Ad1yXTFZhRPySj60zdFh6vdTDTVYOfREfwH5T7w=";
      };
    }
  ];
  concat = inputs.concat.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
    env = old.env // {
      SKIA_BINARIES_URL = "file://${skiaBinaries}/skia-binaries-{key}.tar.gz";
    };
  });

  # Kdenlive builds its Whisper/SAM2 venv with pip, from PyPI CUDA wheels.
  # Those wheels dlopen libstdc++/zlib and the host GPU driver, which NixOS
  # does not put on the default search path, so give them to the process
  # that spawns the venv's Python.
  kdenlive = pkgs.symlinkJoin {
    name = "kdenlive-local-ai";
    paths = [ pkgs.kdePackages.kdenlive ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/kdenlive \
        --suffix LD_LIBRARY_PATH : ${
          pkgs.lib.makeLibraryPath [
            pkgs.stdenv.cc.cc.lib
            pkgs.zlib
          ]
        }:/run/opengl-driver/lib \
        --suffix PATH : ${
          pkgs.lib.makeBinPath [
            pkgs.python3
            pkgs.ffmpeg
          ]
        } \
        --set-default HF_HOME ${userPaths.models}/huggingface
    '';
  };
in
{
  home.packages = [
    concat
    kdenlive
  ];
}
