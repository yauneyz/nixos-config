{
  config,
  pkgs,
  host,
  ...
}:
let
  # Qwen4 (llm-serve's default target) needs llama.cpp v1.1.1+ (ggml-org/llama.cpp#33626).
  # Drop this bump once nixpkgs ships it; the guard below makes it a no-op then.
  llamaCppBase =
    if pkgs.lib.versionAtLeast pkgs.llama-cpp.version "1.1.1" then
      pkgs.llama-cpp
    else
      pkgs.llama-cpp.overrideAttrs (old: rec {
        version = "1.1.1";
        src = pkgs.fetchFromGitHub {
          owner = "ggml-org";
          repo = "llama.cpp";
          tag = "v${version}";
          hash = "sha256-TbaztJwADE4M3BsdAQ/tz44UuzHWDRU6uWZWInzjgLw=";
        };
        npmDepsHash = "sha256-ogXf1Ay3TnCLbkMcXVHdZhxL3PzJdlMT+RyXpcy/Qrw=";
        # Informational only (`llama-server --version`); later -D flags win.
        cmakeFlags = old.cmakeFlags ++ [
          "-DLLAMA_BUILD_NUMBER=12977"
          "-DLLAMA_BUILD_COMMIT=1579b02"
        ];
      });
  llamaCppPackage =
    if host == "desktop" then
      llamaCppBase.override { cudaSupport = true; }
    else
      llamaCppBase;
in
{
  # imports = [ inputs.nix-gaming.nixosModules.default ];
  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      substituters = [
        "https://cache.nixos-cuda.org"
#        "https://nix-community.cachix.org"
#        "https://nix-gaming.cachix.org"
#        "https://hyprland.cachix.org"
#        "https://ghostty.cachix.org"
#        "https://vicinae.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
#        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
#        "nix-gaming.cachix.org-1:nbjlureqMbRAxR1gJ/f3hxemL9svXaZF/Ees8vCUUs4="
#        "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
#        "ghostty.cachix.org-1:QB389yTa6gTyneehvqG58y0WnHjQOqgnA+wBnpWWxns="
#        "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
      ];
    };
  };

  systemd = {
    sleep.settings.Sleep = {
      AllowHibernation = "no";
      AllowHybridSleep = "no";
      AllowSuspendThenHibernate = "no";
    };

    services.nixos-flake-update = {
      description = "Update nixpkgs flake input for nixos-config";
      serviceConfig = {
        Type = "oneshot";
        WorkingDirectory = config.zac.paths.nixosConfig;
        ExecStart = "/run/current-system/sw/bin/nix flake lock --update-input nixpkgs --update-input claude-code --update-input codex-cli-nix";
        User = "zac";
      };
    };

    timers.nixos-flake-update = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "Sun *-*-* 04:00:00";
        RandomizedDelaySec = "1h";
        Persistent = true;
      };
    };
  };

  environment.systemPackages = with pkgs; [
    wget
    curl
    git
    libxcrypt-legacy
    p7zip
    steam-run
    gsettings-desktop-schemas
    lsof
    psmisc
    maim                              # CLI screenshot tool
    slop                              # region selector used with maim
    usbutils                          # provides lsusb
    wineWow64Packages.stable
    winetricks
    llamaCppPackage
    #python3Packages.torch
  ];

  # Upstream Python docs build is currently failing (Sphinx/docutils).
  # Keep package docs out of system-path so rebuilds remain unblocked.
  documentation.doc.enable = false;

  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";
  nixpkgs.config.allowUnfree = true;
  # Required by androidenv (modules/home/languages/android.nix) to fetch the Android SDK.
  nixpkgs.config.android_sdk.accept_license = true;
  nixpkgs.config.permittedInsecurePackages = [
    "pnpm-10.29.2"
    # Zotero bundles its own Firefox ESR 140 runtime, which is now EOL.
    "firefox-esr-140-bin-unwrapped-140.17.0esr"
  ];
  system.stateVersion = "24.05";
}
