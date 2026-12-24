# Remote access to the local LLM (Android and other personal apps)

The desktop's llm-serve endpoint is reachable from your own devices over
Tailscale, at an HTTPS URL that requires an API key. It speaks the
OpenAI-compatible API, so any OpenAI client library works.

- **URL:** `https://desktop.tailfbd7af.ts.net/v1`
- **Auth:** `Authorization: Bearer <key>`
- **Model:** the running target's `served_name`, e.g. `qwen4-35b-a3b-fast`
  (`GET /v1/models` lists it)

It is **tailnet-only**: `tailscale serve`, not Funnel. Devices outside your
tailnet can't reach it at all; the key is a second layer on top of that.

The NixOS module is [`modules/core/llm-remote.nix`](../../core/llm-remote.nix)
(desktop only). Everything below survives rebuilds and reboots.

## How a request flows

```text
Android app
  └─ Tailscale (WireGuard, your tailnet only)
      └─ tailscale serve        https://desktop.tailfbd7af.ts.net:443  (TLS)
          └─ Caddy              127.0.0.1:11440   checks the Bearer key, else 401
              └─ llama-server   127.0.0.1:11434   started by `llm-serve <target>`
```

| Piece | Where it comes from |
|---|---|
| API key | sops secret `llm_api_key` in `secrets/secrets.yaml`, decrypted to `/run/secrets/llm_api_key` |
| Key check | `services.caddy`; the matcher is a sops template, so the key never enters the Nix store. If the secret is missing, Caddy won't start (fails closed). |
| HTTPS on the tailnet | `llm-tailscale-serve.service`, a oneshot that runs `tailscale serve --bg --https=443 …` on every boot and rebuild |
| The model | Not a service. Start it yourself with `llm-serve <target>`. |

llama-server itself stays on loopback with **no** key, so opencode and other
local tools keep using `http://127.0.0.1:11434/v1` unchanged.

## One-time setup

1. **Enable HTTPS certificates for the tailnet.** In the
   [Tailscale admin console → DNS](https://login.tailscale.com/admin/dns), keep
   MagicDNS on and enable **HTTPS Certificates**. Then run:
   ```console
   sudo systemctl restart llm-tailscale-serve
   tailscale serve status   # should show https://desktop.tailfbd7af.ts.net -> http://127.0.0.1:11440
   ```
   Until you do this, the unit logs a reminder and does nothing.
   (`journalctl -u llm-tailscale-serve`)
2. **Install Tailscale on the phone** (Play Store) and sign in to the same
   account. Leave it connected whenever the app should work.
3. **Get the key** to put in the app:
   ```console
   sudo cat /run/secrets/llm_api_key
   ```

## Using it

Start a model on the desktop. It has to be running for the phone to get
answers:

```console
llm-serve qwen-fast            # foreground
# or, detached so it outlives the terminal:
systemd-run --user --unit=llm-serve llm-serve qwen-fast
systemctl --user stop llm-serve
```

Test from any tailnet device:

```console
KEY=$(sudo cat /run/secrets/llm_api_key)   # on the desktop; copy it elsewhere
curl https://desktop.tailfbd7af.ts.net/v1/models -H "Authorization: Bearer $KEY"
curl https://desktop.tailfbd7af.ts.net/v1/chat/completions \
  -H "Authorization: Bearer $KEY" -H 'Content-Type: application/json' \
  -d '{"model":"qwen4-35b-a3b-fast","messages":[{"role":"user","content":"hi"}],"stream":true}'
curl -i https://desktop.tailfbd7af.ts.net/v1/models   # no key -> 401
```

### Android client

Point an OpenAI-compatible client at the base URL. For example, with
[`openai-kotlin`](https://github.com/aallam/openai-kotlin):

```kotlin
val client = OpenAI(
    token = BuildConfig.LLM_API_KEY,          // keep it out of source control
    host = OpenAIHost(baseUrl = "https://desktop.tailfbd7af.ts.net/v1/"),
    timeout = Timeout(socket = 10.minutes),   // long generations
)
client.chatCompletions(ChatCompletionRequest(
    model = ModelId("qwen4-35b-a3b-fast"),
    messages = listOf(ChatMessage(role = ChatRole.User, content = "hi")),
)).collect { chunk -> /* append chunk.choices.first().delta?.content */ }
```

A plain OkHttp + SSE client works too. Send the `Authorization` header and
read the `data:` lines until `data: [DONE]`. The certificate is a real Let's
Encrypt one, so no cleartext or trust exceptions are needed. Qwen4 thinking
targets put their reasoning in `delta.reasoning_content`, separate from
`delta.content`.

## Things to know

- **The desktop must be awake and a target running.** Otherwise the proxy
  returns `502`.
- **One request at a time.** The Qwen targets use `parallel = 1`, so phone and
  opencode requests queue behind each other.
- **Android allows one VPN at a time.** Tailscale can't run beside another VPN
  app.
- **The thinking targets are slow to first token.** For a chat UI, `qwen-fast`
  is the quickest. For short answers, send `"chat_template_kwargs":
  {"enable_thinking": false}` (or use the `voice` target, which has thinking
  off).

## Maintenance

| Task | Command |
|---|---|
| Rotate the key | `sops set secrets/secrets.yaml '["llm_api_key"]' "\"$(openssl rand -hex 32)\""`, then `rebuild`. Caddy restarts automatically. Update the app. |
| Check the pieces | `systemctl status caddy llm-tailscale-serve` · `tailscale serve status` |
| Turn remote access off | Remove `./llm-remote.nix` from `modules/core/default.nix` and `rebuild`. The unit's stop action removes the serve config. To do it right away: `sudo systemctl stop llm-tailscale-serve`. |
| Expose it publicly (not recommended) | That would be `tailscale funnel`. The key would then be the only protection for your GPU. |
