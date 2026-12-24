{ host, userPaths, ... }:
let
  rebuildAlias = "bash ${userPaths.nixosConfig}/scripts/rebuild.sh ${host}";
  rebuildBootAlias = "bash ${userPaths.nixosConfig}/scripts/rebuild.sh ${host} boot";
  llamaServeAlias = "llm-serve";
  vllmServeAlias = "llm-serve qwen-vllm";
  vllmEmbeddingsServeAlias = "llm-serve embeddings";
  snorlaxSrcPath = "${userPaths.development}/snorlax";
  updateTalysmanAlias = "cd ${userPaths.nixosConfig} && nix flake update snorlax --allow-dirty-locks --override-input snorlax \"git+file://$HOME/.snorlax-src?rev=$(git -C $HOME/.snorlax-src rev-parse HEAD)\" && ${rebuildAlias} && sudo systemctl restart talysman";
  talysmanDistAlias = "cd ${snorlaxSrcPath} && pnpm run release:local";
in
{
  programs.zsh = {
    shellAliases = {
      ############################
      # Directory shortcuts
      ############################

      nc = "cd ~/nixos-config";
      mc = "cd ~/nixos-config/modules/core";
      mh = "cd ~/nixos-config/modules/home";
      hypr = "cd ~/nixos-config/modules/home/hyprland";

      res = "cd ~/development/research/";
      ai = "cd ~/development/research/ai";
      rl = "cd ~/development/research/rl";
      mt = "cd ~/development/research/rl/mewtwo";
      koop = "cd ~/development/research/ai/koopman";
      mem = "cd ~/development/research/ai/memory";

      lando = "cd ~/development/Lando/lando-video";

      prod = "cd ~/development/products";
      auto = "cd ~/development/products/auto-content";
      game = "cd ~/development/products/draft-game";

      gos = "cd ~/development/go/gophercises";
      com = "cd ~/development/go/compass";
      pylon = "cd ~/development/go/pylon";
      dex = "cd ~/development/go/wikidex";

      ind = "cd ~/development/indigo";
      iu = "cd ~/development/indigo/app";
      ib = "cd ~/development/indigo/server";
      jir = "cd ~/development/jirachi";
      mew = "cd ~/development/mew";
      nb = "cd ~/development/newbark";
      lt = "cd ~/development/littleroot";
      sl = "cd ~/development/snorlax";
      sbase = "cd ~/development/snorlax/apps/web && supabase start";
      focusd = "cd ~/development/tools/focus";
      dev = "cd ~/development";
      llm = "cd ~/development/llm";
      #sd    = "cd ~/development/stable-diffusion";
      comfy = "cd ~/development/stable-diffusion/ComfyUI";
      video = "cd ~/Games/VideoAI/projects";

      home = "cd ~";

      anki = "cd ~/development/anki";
      org = "cd ~/development/org";

      owl = "cd ~/development/clojure/owl";
      ou = "cd ~/development/clojure/owl/apps/desktop";
      ob = "cd ~/development/clojure/owl/site";
      thc = "cd ~/.config/Thinky";
      antei = "cd ~/development/clojure/owl/antei";

      dot = "cd ~/dotfiles";
      edot = "cd ~/.emacs.d";

      ############################
      # Config / file editing shortcuts
      ############################

      # Edit zsh config in NixOS (updated from ~/.bashrc)
      vbrc = "vim ~/nixos-config/modules/home/zsh/zsh.nix";
      valias = "vim ~/nixos-config/modules/home/zsh/zsh_alias.nix";
      vrun = "vim ${userPaths.nixosConfig}/modules/home/zsh/run-commands.nix";
      vstart = "vim ~/nixos-config/modules/home/scripts/scripts/hypr-startup.sh";

      # Hyperland config (was i3: ii → now hh, opens Hyprland nix)
      hh = "vim ~/nixos-config/modules/home/hyprland/hyprland.nix";

      # Waybar config (was polybar)
      wbar = "vim ~/nixos-config/modules/home/waybar/waybar.nix";

      # Neovim config via Nix (was ~/.config/nvim/init.vim)
      vv = "vim ~/nixos-config/modules/home/nvim.nix";

      # Emacs init
      ee = "vim ~/.emacs.d/init.el";

      # Talysman
      focus = "focus-enable";                  # turn focus blocking on
      unfocus = "focus-disable";               # turn focus blocking off (needs USB key)
      focus-reload = "sudo systemctl restart talysman";
      focus-status = "systemctl status talysman";
      talysman-reload = "sudo systemctl restart talysman";
      talysman-status = "systemctl status talysman";
      vblock = "vim ~/nixos-config/state/talysman-policy.json";
      blocklist-refresh = "command blocklist-refresh";
      update-talysman = updateTalysmanAlias;   # re-lock the Talysman source, rebuild, restart the daemon
      talysman-dist = talysmanDistAlias;       # build AppImage + stage release.nix
      update-snorlax = updateTalysmanAlias;    # source repo alias
      snorlax-dist = talysmanDistAlias;        # source repo alias
      recovery-code = "sudo talysman-svcctl gen-code";

      ############################
      # General commands / tooling
      ############################
      cpy = "copy <";

      # NixOS
      rebuild = rebuildAlias;
      rebuild-boot = rebuildBootAlias;
      rebuild-update = "nix flake update claude-code codex-cli-nix && nh-notify nh os switch";
      rebuild-update-all = "nh-notify nh os switch --update --option max-jobs 2 --option cores 4";

      # LLM server
      llmserve = llamaServeAlias;
      tabbyserve = "llm-serve cydonia-exl3";
      tavernserve = "llm-serve tavern";
      # Keep the web UI directly launchable as well as `llm-serve textgen`.
      textgenserve = "textgen-serve";
      cydonia-serve = "llm-serve cydonia-exl3";
      euryale-serve = "llm-serve euryale";
      vllmserve = vllmServeAlias;
      vllmembedserve = vllmEmbeddingsServeAlias;
      oss-serve = "llm-serve oss";
      w-serve = "llm-serve weird";
      c-serve = "llm-serve cydonia";
      q-serve = "llm-serve qwen";
      qa-serve = "llm-serve qwen-abliterated";

      # Motion helpers
      cd = "z";
      c = "z";

      # Utils
      tt = "gtrash put";
      cat = "bat";
      nano = "micro";
      "mod+g" = "micro";
      code = "codium";
      diff = "delta --diff-so-fancy --side-by-side";
      less = "bat";
      copy = "wl-copy";
      f = "superfile";
      ipy = "ipython";
      icat = "kitten icat";
      dsize = "du -hs";
      pdf = "tdf";
      open = "xdg-open";
      space = "ncdu";
      man = "batman";
      wc = "wc -w";

      # Listing
      l = "eza --icons -a --group-directories-first -1 --no-user --long"; # EZA_ICON_SPACING=2
      tree = "eza --icons --tree --group-directories-first";

      # Nix / nh / nom
      #ns  = "nom-shell --run zsh";
      #nd  = "nom develop --command zsh";
      #nb  = "nom build";
      #nc  = "nh-notify nh clean all --keep 5";
      #nft = "nh-notify nh os test";
      # nix-search = "nh search";

      # Python env helpers
      piv = "python -m venv .venv";
      psv = "source .venv/bin/activate";

      cl = "claude";
      co = "codex";
      oc = "opencode";
      clr = "claude --resume";

      ############################
      # Safety
      ############################

      rm = "rm -i";
      mv = "mv -i";
      cp = "cp -i";
      # alias rm="gio trash"

      ############################
      # Listing / directories / motion
      ############################

      ls = "ls --color";
      ll = "ls -alrtF --color";
      la = "ls -A";
      lal = "ls -al";
      dir = "ls --color=auto --format=vertical";
      vdir = "ls --color=auto --format=long";
      m = "less";
      ".." = "cd ..";
      "..." = "cd ..; cd ..";
      md = "mkdir";
      du = "du -ch --max-depth=1";
      treeacl = "tree -A -C -L 2";

      grep = "grep -n --color=auto";
      gg = "grep -rn --color=auto";

      ############################
      # Standard dirs / language helpers
      ############################

      # Standard Directories
      # (home already defined above in directory section)

      # Python
      p = "python";
      pip = "pip3";
      freeze = "pip freeze";
      freezer = "pip freeze >| requirements.txt";

      # Heroku Git
      ph = "git push heroku";
      po = "git push origin";

      # Virtual env
      va = "source .venv/bin/activate";
      da = "deactivate";

      # Editors
      vim = "nvim";
      v = "vim";

      ############################
      # Bun shortcuts
      ############################
      jdev = "cd ~/development/jirachi && bun run dev";

      ############################
      # Node shortcuts
      ############################

      # Keep nom/nh meanings for ns/nd/nb/nc; use separate names for Node
      ns = "npm run start";
      nd = "npm run develop";
      na = "shadow-cljs watch antei-lib";
      test = "npx shadow-cljs compile test";
      tw = "npx shadow-cljs watch test";
      ac = "npm run antei:compile";
      at = "npm run antei";

			bump-patch = "npm run release:bump -- patch";

      ############################
      # pnpm shortcuts
      ############################
      pd = "pnpm dev";
      pb = "pnpm build:dev";

      ############################
      # Misc config / apps
      ############################

      # Hyperland display sleep toggle (same key combo wakes it)
      slp = "sleep 3; hyprctl dispatch dpms toggle";

      # Apps / shortcuts
      ex = "exit";

      ############################
      # Heroku
      ############################

      ho = "heroku open";
      hl = "heroku local";

      ############################
      # Projects / scripts
      ############################

      # Screenplay
      mkft = "screenplain ~/development/screenplay/markov/markov.fountain ~/development/screenplay/markov/markov.pdf";

      # Jekyll
      # Nix's jekyll lacks jekyll-feed; _config.local.yml (per-site) drops it.
      js = "nix-shell -p jekyll --run \"jekyll serve --livereload --config _config.yml,_config.local.yml\"";

      ############################
      # System / misc tools
      ############################

      smi = "nvidia-smi";
      audio = "wpctl status";
      unmount = "sudo umount -l /media/usb";
      "mount-key" = "sudo mount /dev/sdc2 /media/usb";

      ############################
      # Clojure
      ############################

      cljs = "shadow-cljs";
      default = "cp -f electron/resources/default-state.edn electron/resources/storage/app-state.edn";
      ld = "set -a; source .env; set +a; lein ring server-headless 3000";
    };
  };
}
