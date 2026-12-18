{ pkgs, ... }:
{
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # lowLatency.enable = true;

    wireplumber.configPackages = [
      (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/51-modi-unmute.conf" ''
        monitor.alsa.rules = [
          {
            matches = [
              {
                device.name = "~alsa_card.usb-Schiit_Audio_USB_Modi.*"
              }
            ]
            actions = {
              update-props = {
                api.alsa.soft-mixer = true
              }
            }
          }
        ]

        node.rules = [
          {
            matches = [
              {
                node.name = "~alsa_output.usb-Schiit_Audio_USB_Modi.*"
              }
            ]
            actions = {
              update-props = {
                audio.mute = false
                audio.volume = 0.65
              }
            }
          }
        ]
      '')
      # Register the auto-default script below with the main profile.
      (pkgs.writeTextDir "share/wireplumber/wireplumber.conf.d/52-bluetooth-auto-default.conf" ''
        wireplumber.components = [
          {
            name = "custom/bt-headphones-default.lua", type = script/lua
            provides = custom.bt-headphones-default
          }
        ]
        wireplumber.profiles = {
          main = {
            custom.bt-headphones-default = required
          }
        }
      '')
    ];

    # When the Sony WH-1000XM headphones connect, make them the configured
    # default sink. On disconnect WirePlumber's default-node history falls
    # back to the previously configured sink (e.g. the Modi).
    wireplumber.extraScripts."custom/bt-headphones-default.lua" = ''
      local metadata_om = ObjectManager {
        Interest {
          type = "metadata",
          Constraint { "metadata.name", "=", "default" },
        }
      }

      local sinks_om = ObjectManager {
        Interest {
          type = "node",
          Constraint { "media.class", "=", "Audio/Sink" },
          Constraint { "node.name", "#", "bluez_output.*" },
        }
      }

      sinks_om:connect("object-added", function (_, node)
        local props = node.properties
        local desc = props["node.description"] or ""
        local name = props["node.name"]
        if not desc:find("WH%-1000XM") then
          return
        end
        local metadata = metadata_om:lookup()
        if metadata == nil then
          return
        end
        Log.info("bt-headphones-default: setting default sink to " .. name)
        metadata:set(0, "default.configured.audio.sink", "Spa:String:JSON",
          Json.Object { ["name"] = name }:to_string())
      end)

      metadata_om:activate()
      sinks_om:activate()
    '';
  };
  hardware.alsa.enablePersistence = true;
  environment.systemPackages = with pkgs; [ pulseaudioFull ];
}
