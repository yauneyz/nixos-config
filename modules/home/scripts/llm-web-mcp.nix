# MCP server (stdio) that gives a local model web search and page reading.
# Shared by opencode (packages/cli.nix) and llama-server (llm-serve.toml).
{
  writeShellApplication,
  mcp-searxng,
  searxngPort,
}:
writeShellApplication {
  name = "llm-web-mcp";
  runtimeInputs = [ mcp-searxng ];
  text = ''
    export SEARXNG_URL="http://127.0.0.1:${toString searxngPort}"
    # Keep schemas and results small: qwen-fast has only 32k of context.
    # Lite schemas cost ~750 tokens instead of ~3000.
    export SEARXNG_LITE_TOOLS=true
    export SEARXNG_MAX_RESULTS=8
    export URL_READ_MAX_CHARS=20000
    # Reading loopback, LAN and tailnet addresses stays blocked (the default):
    # a web page must not be able to steer the model into local services.
    unset MCP_HTTP_ALLOW_PRIVATE_URLS MCP_HTTP_PORT
    exec mcp-searxng "$@"
  '';
}
