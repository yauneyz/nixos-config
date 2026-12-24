{ pkgs, lib, host, ... }:
let
  # Sidebar entries for browsing the desktop over SFTP. gvfs's sftp backend
  # (services.gvfs in modules/core/services.nix) shells out to ssh, so the
  # `desktop` alias from modules/home/ssh.nix and Tailscale SSH auth apply.
  # ~/ on the desktop already carries the /data bind mounts
  # (hosts/desktop/home-mounts.nix); /data is there for everything else.
  remoteBookmarks = lib.optionals (host != "desktop") [
    "sftp://desktop/home/zac Desktop (home)"
    "sftp://desktop/data Desktop (/data)"
  ];
in
{
  home.packages = with pkgs; [ nautilus ];

  # Bookmarks stay a normal, Nautilus-editable file: add the remote entries
  # only if they are missing rather than letting home-manager own the file.
  home.activation.nautilusRemoteBookmarks = lib.mkIf (remoteBookmarks != [ ]) (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      bookmarks="''${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0/bookmarks"
      run mkdir -p "$(dirname "$bookmarks")"
      run touch "$bookmarks"
      ${lib.concatMapStrings (b: ''
        grep -qxF ${lib.escapeShellArg b} "$bookmarks" \
          || run sh -c 'printf "%s\n" "$1" >> "$2"' _ ${lib.escapeShellArg b} "$bookmarks"
      '') remoteBookmarks}
    ''
  );

  dconf.settings = {
    "org/gnome/nautilus/preferences" = {
      always-use-location-entry = true;
      default-folder-viewer = "list-view";
      default-sort-in-reverse-order = false;
      default-sort-order = "name";
      default-zoom-level = "small";
      enable-delete = false;
      search-filter-time-type = "last-modified";
      show-hidden-files = true;
      thumbnail-limit = 10485760;
    };

    "org/gnome/nautilus/list-view" = {
      default-column-order = [ "name" "size" "type" "date_modified" ];
      default-visible-columns = [ "name" "size" "type" "date_modified" ];
      default-zoom-level = "small";
      use-tree-view = true;
    };

    "org/gnome/nautilus/window-state" = {
      maximized = true;
      sidebar-width = 220;
      start-with-sidebar = true;
    };
  };
}
