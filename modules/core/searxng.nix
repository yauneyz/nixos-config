{ lib, pkgs, ... }:
{
  # Private web search for the local LLM (no API key). Used through the
  # llm-web-mcp server by opencode and llama-server; see "Web search" in
  # modules/home/scripts/README-llm-serving.md. Also usable in a browser at
  # http://127.0.0.1:11441.
  services.searx = {
    enable = true;
    package = pkgs.searxng;
    settings = {
      general.enable_metrics = false;
      server = {
        # Loopback only, so there is no rate limiter or firewall opening.
        # 8888 (the SearXNG default) belongs to the atuin server.
        bind_address = "127.0.0.1";
        port = 11441;
        # Only signs image-proxy URLs, which are off. Not a credential, but
        # SearXNG refuses to start with its placeholder value.
        secret_key = "loopback-only-not-a-secret";
        limiter = false;
        image_proxy = false;
      };
      # The JSON API is off by default; the MCP server needs it.
      search.formats = [
        "html"
        "json"
      ];
      # Google CSE and DuckDuckGo are on by default. Bing is a second source for
      # when they answer with a CAPTCHA or rate limit.
      engines = [
        {
          name = "bing";
          disabled = false;
        }
      ];
    };
  };

  # The module has no restart policy; don't lose search until the next boot.
  systemd.services.searx.serviceConfig = {
    Restart = lib.mkDefault "on-failure";
    RestartSec = lib.mkDefault 5;
  };
}
