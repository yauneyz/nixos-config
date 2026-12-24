{ config, lib, ... }:
let
  enabled = config.zac.desktop.shell.backend == "legacy";
in
{
  # The bar uses its own translucent surfaces and module hierarchy while still
  # consuming the shared Stylix palette in style.nix.
  stylix.targets.waybar.enable = false;

  programs.waybar = {
    enable = enabled;
    # Run as a user service so the bar is restarted if it dies and its output
    # reaches the journal (journalctl --user -u waybar).
    systemd.enable = true;
  };

  # Upstream only restarts on failure; also cover a clean but unexpected exit.
  # An explicit `systemctl stop` (toggle-waybar) still keeps the bar hidden.
  systemd.user.services.waybar = lib.mkIf enabled {
    Service = {
      Restart = lib.mkForce "always";
      RestartSec = 2;
    };
  };
}
