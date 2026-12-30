{ pkgs, inputs, osConfig, lib, ... }:
let
  # codex-cli-nix now packages the "code mode" host binary and wrapper itself.
  # Supply a non-deprecated platform alias until its remaining stdenv.isLinux
  # checks switch to stdenv.hostPlatform.isLinux.
  codexStdenv = pkgs.stdenv // {
    isLinux = pkgs.stdenv.hostPlatform.isLinux;
  };
  codexLatest =
    inputs.codex-cli-nix.packages.${pkgs.stdenv.hostPlatform.system}.default.override
      { stdenv = codexStdenv; };

  llmRegistry = builtins.fromTOML (builtins.readFile ../scripts/llm-serve.toml);
  qwen = llmRegistry.targets.qwen;
  qwenAbliterated = llmRegistry.targets.qwen-abliterated;
  qwenFast = llmRegistry.targets.qwen-fast;
  llmWebMcp = pkgs.callPackage ../scripts/llm-web-mcp.nix {
    searxngPort = osConfig.services.searx.settings.server.port;
  };
  useDesktop = osConfig.networking.hostName == "laptop";
  inherit (llmRegistry.defaults) host port;
  opencodePort = if useDesktop then 11439 else port;
  opencodeModel = "llama-cpp/${if useDesktop then qwenFast.served_name else qwen.served_name}";
  # One opencode model per llm-serve target. All share the llama-cpp port, so
  # pick the model in opencode (/models) that matches the running target.
  opencodeLocalModel = name: target: {
    name = name;
    capabilities = {
      tools = true;
      input = [ "text" ];
      output = [ "text" ];
    };
    limit = {
      context = target.ctx_size;
      output = 8192;
    };
    compatibility.reasoningField = "reasoning_content";
  };
in
{
  # Forward each laptop connection over Tailscale SSH only when needed.
  # Leave the normal llm-serve port free for a local backend.
  systemd.user.sockets.opencode-desktop = lib.mkIf useDesktop {
    Unit.Description = "OpenCode connection to desktop llama.cpp";
    Socket = {
      ListenStream = "127.0.0.1:${toString opencodePort}";
      Accept = true;
    };
    Install.WantedBy = [ "sockets.target" ];
  };

  systemd.user.services."opencode-desktop@" = lib.mkIf useDesktop {
    Unit.Description = "Forward OpenCode request to desktop llama.cpp";
    Service = {
      ExecStart = "${pkgs.openssh}/bin/ssh -T -S none -o BatchMode=yes -o ConnectTimeout=10 -W ${host}:${toString port} desktop";
      StandardInput = "socket";
      StandardOutput = "socket";
      StandardError = "journal";
    };
  };

  xdg.configFile."opencode/opencode.json".text = builtins.toJSON {
    "$schema" = "https://opencode.ai/config.json";
    model = opencodeModel;
    agents.title.model = opencodeModel;
    # Compact with headroom left: the summary request itself has to fit in the
    # window, and one large tool result can jump tens of thousands of tokens.
    compaction.buffer = "20%";
    # Web search and page reading through the local SearXNG. This replaces the
    # built-in websearch tool, which sends queries to a hosted provider.
    websearch = false;
    mcp.servers.web = {
      type = "local";
      command = [ "${llmWebMcp}/bin/llm-web-mcp" ];
      # Offer the tools directly instead of through generated code.
      codemode = false;
    };
    # Start the backend with `llm-serve qwen` (or `llm-serve qwen-abliterated` / `llm-serve qwen-fast`), which resolves the GGUF under LLAMA_MODELS_DIR.
    providers.llama-cpp = {
      name = if useDesktop then "Desktop llama.cpp" else "Local llama.cpp";
      package = "@opencode/ai/providers/openai-compatible";
      settings.baseURL = "http://${host}:${toString opencodePort}/v1";
      models = {
        ${qwen.served_name} = opencodeLocalModel "Qwen4 35B-A3B" qwen;
        ${qwenAbliterated.served_name} = opencodeLocalModel "Qwen4 35B-A3B abliterated" qwenAbliterated;
        ${qwenFast.served_name} = opencodeLocalModel "Qwen4 35B-A3B fast (32k, full GPU)" qwenFast;
      };
    };
  };

  home.packages = with pkgs; [
    ## Better core utils
    duf                               # disk information
    eza                               # ls replacement
    fd                                # find replacement
    gping                             # ping with a graph
    gtrash                            # rm replacement, put deleted files in system trash
    hexyl                             # hex viewer
    man-pages                         # extra man pages
    dust                              # disk usage tree
    ncdu                              # disk space
    ripgrep                           # grep replacement
    python3Packages.grip              # GitHub Markdown preview
    tldr

    ## Coding agents
    llmWebMcp                         # web search MCP server; llama-server finds it on PATH
    antigravity-cli
    claude-code
    codexLatest                       # codex CLI (fast-updating flake)
    opencode
    bubblewrap                        # bwrap: sandbox backend codex looks for on PATH

    ## Tools / useful cli
    aoc-cli                           # Advent of Code command-line tool
    awscli2
    azure-cli
    asciinema
    asciinema-agg
    binsider
    bitwise                           # cli tool for bit / hex manipulation
    broot                             # tree files view
    caligula                          # User-friendly, lightweight TUI for disk imaging
    hyperfine                         # benchmarking tool
    pastel                            # cli to manipulate colors
    scooter                           # Interactive find and replace in the terminal
    stripe-cli                        # Stripe CLI
    swappy                            # snapshot editing tool
    tdf                               # cli pdf viewer
    tokei                             # project line counter
    mprocs                            # run several long-lived commands in one TUI
    ouch                              # (de)compress any archive format: ouch d / ouch c

    ## PDF CLI
    qpdf                              # lossless PDF surgery: merge/split/decrypt/repair/linearize
    mupdf                             # mutool: fast render/extract/clean + `mupdf` viewer
    pdfgrep                           # grep inside PDFs
    ripgrep-all                       # rga: ripgrep through PDFs, EPUBs, Office docs, archives
    (writeShellApplication {
      # EPUB -> audiobook with Kokoro TTS. Not in nixpkgs; uvx keeps it in its
      # own cached venv (UV_CACHE_DIR). Use --cuda for the GPU.
      #   audiblez book.epub -v af_heart -s 1.0 --cuda -o ~/Audiobooks
      name = "audiblez";
      runtimeInputs = [
        uv
        ffmpeg
        espeak-ng
      ];
      text = ''
        # torch/numpy wheels need libstdc++ + zlib; libcuda comes from the driver.
        export LD_LIBRARY_PATH="/run/opengl-driver/lib:${lib.makeLibraryPath [ stdenv.cc.cc.lib zlib ]}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        exec uvx --python 3.12 audiblez "$@"
      '';
    })
    translate-shell                   # cli translator
    woomer
    yt-dlp-light

    ## TUI
    epy                               # ebook reader
    glow                              # Markdown reader
    gtt                               # google translate TUI
    programmer-calculator
    toipe                             # typing test in the terminal
    ttyper                            # cli typing test

    ## Monitoring / fetch
    htop
    onefetch                          # fetch utility for git repo
    wavemon                           # monitoring for wireless network devices

    ## Fun / screensaver
    asciiquarium-transparent
    cbonsai
    cmatrix
    countryfetch
    cowsay
    figlet
    fortune
    lavat
    lolcat
    pipes
    sl
    tty-clock

    ## Multimedia
    imv
    lowfi
    # mpv managed declaratively in ../mpv.nix

    ## Utilities
    entr                              # perform action when file change
    enchant_2                         # spellchecking utilities
    ffmpeg
    file                              # Show file information
    heroku                            # Heroku CLI
    (writeShellApplication {
      name = "vercel";
      runtimeInputs = [
        nodejs
        pnpm
      ];
      text = ''
        # pnpm 10+ blocks dependency build scripts by default (ERR_PNPM_IGNORED_BUILDS);
        # vercel's esbuild dependency needs its postinstall to fetch the platform binary.
        exec pnpm dlx --allow-build=esbuild vercel@latest "$@"
      '';
    })
    caffeine-ng                       # Tray toggle to inhibit screensaver/sleep
    fpm                               # Effing Package Management
    jq                                # JSON processor
    killall
    libnotify
    mimeo
    openssl
    pamixer                           # pulseaudio command line mixer
    wiremix                           # PipeWire mixer TUI
    bluetui                           # Bluetooth TUI
    playerctl                         # controller for media players
    postgresql                        # PostgreSQL client tools (psql, etc.)
    poweralertd
    powershell                        # pwsh: electron-builder's native Azure Trusted Signing
                                       # (Invoke-TrustedSigning) needs it + wine to cross-sign
                                       # Windows installers from Linux (snorlax release:upload:win)
    slurp                             # select region on screen (Wayland)
    grim                              # screenshot utility (Wayland)
    udiskie                           # Automounter for removable media
    unzip
    wget
    wl-clipboard                      # clipboard utils for wayland (wl-copy, wl-paste)
    xdg-utils

    winetricks
    wineWow64Packages.waylandFull
    dpkg                              # dpkg-scanpackages: signed APT repo publishing (snorlax release:both)
    rpm                               # rpmbuild: snorlax .rpm target (electron-builder via fpm)
    libarchive                        # bsdtar: snorlax .pacman target (electron-builder via fpm)
    zstd                              # pacman package compression
  ] ++ lib.optional (shortpost.releaseAvailable or false) shortpost;
}
