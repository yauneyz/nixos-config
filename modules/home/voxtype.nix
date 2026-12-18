# Voxtype: local voice dictation typed at the cursor (Wayland, via wtype).
#
# Engine: NVIDIA Parakeet Unified EN 0.6B (full precision), in streaming mode:
# text is typed at the cursor while you speak, with punctuation/capitalization.
#
# nixpkgs ships CPU/Vulkan/HIP/ONNX variants but no CUDA one, so on the desktop
# we build voxtype's ONNX engines against a CUDA ONNX Runtime. Other hosts use
# nixpkgs' CPU ONNX build with the same model (Parakeet is fast on CPU too).
#
# The daemon runs as a user service; Hyprland drives it (see hyprland/binds.nix):
#   CTRL + Space        toggle: press to start, press again to stop
# Streaming needs toggle mode. There is no push-to-talk bind: text typed while
# CTRL is held would reach Hyprland as CTRL+<key> shortcuts.
{
  pkgs,
  lib,
  host,
  ...
}:
let
  # Built locally, for the RTX 4090's architecture (sm_89) only: the default
  # capability list has ten architectures and multiplies the kernel build.
  # NCCL (multi-GPU) and TensorRT are left out; voxtype uses neither. Only
  # cudaPackages comes from the sm_89 set: taking onnxruntime from it as a
  # whole would also rebuild its other deps (OpenCV, OpenVINO) with CUDA.
  onnxruntimeCuda = pkgs.onnxruntime.override {
    cudaSupport = true;
    inherit cudaPackages;
    ncclSupport = false;
    tensorrtSupport = false;
  };

  inherit (pkgs.pkgsForCudaArch.sm_89) cudaPackages;

  # - parakeet-cuda registers ONNX Runtime's CUDA execution provider; the
  #   provider library itself comes from onnxruntimeCuda at runtime.
  # - onnx-load-dynamic marks the build as using a system ONNX Runtime.
  #   Without it, voxtype's CUDA probe insists on CUDA 12 (the major of its
  #   bundled ORT), rejects nixpkgs' CUDA 13, and silently runs on CPU.
  cudaFeatures = [
    "parakeet-cuda"
    "onnx-load-dynamic"
  ];

  voxtypeCuda =
    (pkgs.voxtype.override {
      onnxSupport = true;
      onnxruntime = onnxruntimeCuda;
    }).overrideAttrs
      (old: {
        pname = "voxtype-cuda";
        # buildRustPackage copies buildFeatures into cargoBuildFeatures at
        # construction, so the cargo-facing attrs are the ones to extend.
        cargoBuildFeatures = old.cargoBuildFeatures ++ cudaFeatures;
        cargoCheckFeatures = old.cargoCheckFeatures ++ cudaFeatures;
        # The CUDA probe dlopens libcudart before ONNX Runtime is involved,
        # and the CUDA EP needs the driver's libcuda; put both on the path.
        postInstall = old.postInstall + ''
          wrapProgram $out/bin/voxtype \
            --prefix LD_LIBRARY_PATH : ${
              lib.makeLibraryPath [
                cudaPackages.cuda_cudart
                pkgs.addDriverRunpath.driverLink
              ]
            }
        '';
      });

  package = if host == "desktop" then voxtypeCuda else pkgs.voxtype-onnx;

  # Streaming (typing as you speak) needs a cache-aware model with a
  # SentencePiece tokenizer.model; Parakeet TDT v3 has neither, so this is
  # Parakeet Unified EN 0.6B, the model voxtype itself picks for streaming.
  # English only. Pinned to a repo revision so the hashes stay valid.
  modelRev = "09e9060322d99c5f070010724786e6ee090fd51d";
  modelFile = name: hash: {
    inherit name;
    path = pkgs.fetchurl {
      url = "https://huggingface.co/bobNight/parakeet-unified-en-0.6b-onnx/resolve/${modelRev}/${name}";
      inherit hash;
    };
  };
  parakeetModel = pkgs.linkFarm "parakeet-unified-en-0.6b" [
    (modelFile "encoder.onnx" "sha256-UAg90LKvUDuH6o/Pn9fX3BXdoxMOQRMBfIs37QBBi6Q=")
    (modelFile "encoder.onnx.data" "sha256-wFSyky7hOqOe2EmCo5mCLzGTMR+2/Y4eIEVmciYUvYc=")
    (modelFile "decoder_joint.onnx" "sha256-ZGSMkZNepIGenDHqiiDwEdOxyWC+OGHLi8dN8CWc2Zg=")
    (modelFile "tokenizer.model" "sha256-B9TlpjhApTqy1NEG0odHaBQ/s/vdR5OLORDS2gW/sKk=")
    (modelFile "vocab.txt" "sha256-rmHJt0PLR8BM5vsTBEQhBkbtD0DJU8d+4YVRhZYK+U8=")
  ];

  settings = {
    engine = "parakeet";
    # Required for `voxtype record toggle` and `voxtype status`.
    state_file = "auto";
    # Hotkeys come from Hyprland binds, not voxtype's evdev listener.
    hotkey = {
      enabled = false;
      mode = "toggle";
    };
    audio = {
      device = "default";
      sample_rate = 16000;
      max_duration_secs = 300;
    };
    parakeet = {
      model = "${parakeetModel}";
      # Type text live while recording (toggle only; see the header).
      streaming = true;
      # parakeet-rs requires multiples of 80 ms. Use its Unified defaults
      # because Voxtype 1.1.1's 0.5/1.5/0.5 defaults fail validation.
      streaming_chunk_secs = 0.56;
      streaming_left_context_secs = 5.6;
      streaming_right_context_secs = 0.56;
      on_demand_loading = false;
    };
    output = {
      mode = "type";
      # Warm up wtype's virtual keyboard before each burst on Hyprland.
      pre_type_delay_ms = 50;
      wtype_shift_prefix = true;
      fallback_to_clipboard = true;
    };
  };
  configFile = (pkgs.formats.toml { }).generate "voxtype-config.toml" settings;
in
{
  home.packages = [ package ];

  xdg.configFile."voxtype/config.toml".source = configFile;

  systemd.user.services.voxtype = {
    Unit = {
      Description = "Voxtype voice-to-text daemon";
      Documentation = "https://voxtype.io";
      PartOf = [ "graphical-session.target" ];
      After = [
        "graphical-session.target"
        "pipewire.service"
        "pipewire-pulse.service"
      ];
    };
    Service = {
      # Include the config path so Home Manager restarts a stale daemon.
      ExecStart = "${lib.getExe package} --config ${configFile} daemon";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
