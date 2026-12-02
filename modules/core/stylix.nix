{
  pkgs,
  lib,
  config,
  ...
}:
let
  wallpaperPath = ../../wallpapers/winter-comet-4k.png;

  # Midnight-navy surfaces and snow-white text with comet blue as the primary
  # accent, tuned for the winter wallpaper pair (winter-comet-4k + portrait
  # aurora road). Sky pink-violet is secondary; aurora green, ice teal and
  # moonlight gold cover status colors.
  winterComet = {
    scheme = "Winter Comet";
    author = "Zac Yauney";
    base00 = "080c18";
    base01 = "0e1424";
    base02 = "1a2238";
    base03 = "46557a";
    base04 = "93a3c6";
    base05 = "dce4f2";
    base06 = "eaf0fa";
    base07 = "f7f9fd";
    base08 = "f2708a";
    base09 = "f4a07a";
    base0A = "f2d48a";
    base0B = "8fe0b8";
    base0C = "7fe0e0";
    base0D = "7cb8ff";
    base0E = "e49ae0";
    base0F = "a990d8";
  };

in
{
  stylix = {
    enable = true;
    enableReleaseChecks = false;
    autoEnable = true; # Auto-theme installed applications

    targets = {
      # Disable GRUB theming (using custom theme instead)
      grub.enable = false;

      # Disable kmscon theming: stylix's kmscon module still sets the removed
      # services.kmscon.{extraConfig,fonts} options, which newer nixpkgs rejects.
      # We don't use kmscon, so just turn the target off.
      kmscon.enable = false;

      # SDDM is our display manager. The ReGreet target still writes the renamed
      # programs.regreet options on nixpkgs 26.11 even when ReGreet is disabled.
      regreet.enable = false;
    };

    # Wallpaper (required)
    image = wallpaperPath;
    base16Scheme = winterComet;

    # Polarity (matters for wallpaper-derived colors)
    polarity = "dark";

    # Font configuration
    fonts = {
      serif = {
        package = pkgs.dejavu_fonts;
        name = "DejaVu Serif";
      };
      sansSerif = {
        package = pkgs.dejavu_fonts;
        name = "DejaVu Sans";
      };
      monospace = {
        package = pkgs.maple-mono-custom;
        name = "Maple Mono";
      };
      emoji = {
        package = pkgs.noto-fonts-color-emoji;
        name = "Noto Color Emoji";
      };

      sizes = {
        applications = 12;
        terminal = 16;
        desktop = 12;
        popups = 12;
      };
    };

    # Cursor theme
    cursor = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
      size = 24;
    };

    # Opacity settings
    opacity = {
      terminal = 0.80;
      applications = 0.98;
      popups = 0.96;
      desktop = 0.94;
    };
  };
}
