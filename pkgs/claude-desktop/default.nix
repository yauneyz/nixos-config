{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  makeWrapper,
  alsa-lib,
  at-spi2-atk,
  cairo,
  coreutils,
  cups,
  dbus,
  dconf,
  expat,
  git,
  gsettings-desktop-schemas,
  gtk3,
  glib,
  libdrm,
  libgbm,
  libGL,
  libcap_ng,
  libseccomp,
  libsecret,
  libuuid,
  libx11,
  libxcb,
  libxcomposite,
  libxdamage,
  libxext,
  libxfixes,
  libxkbcommon,
  libxrandr,
  libxtst,
  nspr,
  nss,
  pango,
  pipewire,
  systemdLibs,
  writeShellScript,
  xdg-utils,
}:

let
  source = import ./source.nix;

  # At startup the app replaces its own PATH with a fixed list of system
  # directories that omits /etc/profiles/per-user/*/bin. xdg-open then finds the
  # default browser's .desktop file but not its binary, and gives up silently,
  # so "Continue with Google" never opens a browser. xdg-open falls back to
  # $BROWSER, so point that here and retry with the PATH the app started with.
  openWithStartPath = writeShellScript "claude-desktop-open" ''
    export PATH="''${CLAUDE_DESKTOP_LAUNCH_PATH:-$PATH}"
    unset BROWSER # avoid recursing if nothing can open the URL
    exec ${xdg-utils}/bin/xdg-open "$@"
  '';
in
stdenvNoCC.mkDerivation {
  pname = "claude-desktop";
  inherit (source) version;

  src = fetchurl source.src;

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    makeWrapper
  ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    cairo
    cups
    dbus
    expat
    gtk3
    glib
    libdrm
    libgbm
    libGL
    libcap_ng
    libseccomp
    libsecret
    libuuid
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    libxtst
    nspr
    nss
    pango
    pipewire
    systemdLibs
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb --fsys-tarfile "$src" | tar --extract
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin" "$out/lib" "$out/share"
    cp -r usr/lib/claude-desktop "$out/lib/"
    cp -r usr/share/applications usr/share/icons "$out/share/"

    # A per-user Nix package cannot install Electron's setuid sandbox helper.
    # Keep the helper non-setuid and use Electron's namespace-free fallback.
    chmod 0755 "$out/lib/claude-desktop/chrome-sandbox"
    makeWrapper "$out/lib/claude-desktop/claude-desktop" "$out/bin/claude-desktop" \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --add-flags "--no-sandbox --disable-gpu-sandbox" \
      --prefix PATH : "${
        lib.makeBinPath [
          coreutils
          git
          xdg-utils
        ]
      }" \
      --run 'export CLAUDE_DESKTOP_LAUNCH_PATH="$PATH"' \
      --set BROWSER "${openWithStartPath}" \
      --prefix XDG_DATA_DIRS : "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}" \
      --prefix XDG_DATA_DIRS : "${gtk3}/share/gsettings-schemas/${gtk3.name}" \
      --prefix GIO_EXTRA_MODULES : "${dconf.lib}/lib/gio/modules" \
      --set GDK_PIXBUF_MODULE_FILE "$GDK_PIXBUF_MODULE_FILE"

    runHook postInstall
  '';

  meta = {
    description = "Official Claude desktop app for Linux";
    homepage = "https://code.claude.com/docs/en/desktop-linux";
    license = lib.licenses.unfree;
    mainProgram = "claude-desktop";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
