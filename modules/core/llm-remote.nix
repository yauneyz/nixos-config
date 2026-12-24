{
  config,
  host,
  lib,
  pkgs,
  ...
}:
let
  # llm-serve's llama-server/vLLM port (modules/home/scripts/llm-serve.toml).
  # It stays bound to loopback with no auth, so opencode and other local tools
  # keep working unchanged.
  llmPort = 11434;
  # Loopback-only Caddy listener that checks the API key, then proxies to
  # llmPort. Only `tailscale serve` talks to it.
  proxyPort = 11440;
  # Served at https://<host>.<tailnet>.ts.net (tailnet-only; not Funnel).
  httpsPort = 443;

  authTemplate = config.sops.templates."llm-remote-auth.caddy";

  tailscale = lib.getExe config.services.tailscale.package;
  jq = lib.getExe pkgs.jq;
in
lib.mkIf (host == "desktop") {
  # Remote access to the local LLM for personal apps (Android etc.).
  # Path: phone -> Tailscale (WireGuard) -> tailscale serve (HTTPS) ->
  #       Caddy :11440 (Bearer key check) -> llama-server :11434.
  # See modules/home/scripts/README-llm-remote.md.

  sops.secrets.llm_api_key = { };

  # The matcher lives in a sops template, not the Nix store. If the secret is
  # missing, the import fails and Caddy refuses to start (fail closed), rather
  # than comparing against an empty key.
  sops.templates."llm-remote-auth.caddy" = {
    owner = config.services.caddy.user;
    mode = "0400";
    content = ''
      @authorized header Authorization "Bearer ${config.sops.placeholder.llm_api_key}"
    '';
    restartUnits = [ "caddy.service" ];
  };

  services.caddy = {
    enable = true;
    # Plain HTTP on loopback; Tailscale terminates TLS.
    globalConfig = ''
      auto_https off
    '';
    extraConfig = ''
      http://:${toString proxyPort} {
        bind 127.0.0.1 ::1
        import ${authTemplate.path}

        handle @authorized {
          # Streaming (SSE) responses are flushed immediately by default.
          reverse_proxy 127.0.0.1:${toString llmPort}
        }

        handle {
          header Content-Type application/json
          respond `{"error":{"message":"invalid or missing API key","type":"authentication_error"}}` 401
        }
      }
    '';
  };

  # `tailscale serve` state lives in tailscaled; this unit reasserts it on
  # every boot and rebuild, so it can't silently drift or disappear.
  systemd.services.llm-tailscale-serve = {
    description = "Expose the authenticated LLM proxy on the tailnet over HTTPS";
    after = [
      "tailscaled.service"
      "caddy.service"
      "network-online.target"
    ];
    wants = [
      "tailscaled.service"
      "network-online.target"
    ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStop = "${tailscale} serve --https=${toString httpsPort} off";
    };
    # Exits 0 with a log message (not a failure) when Tailscale isn't logged in
    # or the tailnet lacks HTTPS certificates, so rebuilds don't report a failed
    # unit. Restart this unit once that's fixed.
    script = ''
      state=""
      for _ in $(seq 1 30); do
        state="$(${tailscale} status --json 2>/dev/null | ${jq} -r '.BackendState // empty')"
        [ "$state" = Running ] && break
        sleep 2
      done
      if [ "$state" != Running ]; then
        echo "Tailscale is not running (state: ''${state:-unknown}); not configuring serve." >&2
        exit 0
      fi

      certs="$(${tailscale} status --json | ${jq} -r '.CertDomains // [] | length')"
      if [ "$certs" = 0 ]; then
        echo "Tailnet HTTPS certificates are disabled. Enable them at" >&2
        echo "https://login.tailscale.com/admin/dns, then run:" >&2
        echo "  sudo systemctl restart llm-tailscale-serve" >&2
        exit 0
      fi

      ${tailscale} serve --bg --yes --https=${toString httpsPort} http://127.0.0.1:${toString proxyPort}
      ${tailscale} serve status
    '';
  };
}
