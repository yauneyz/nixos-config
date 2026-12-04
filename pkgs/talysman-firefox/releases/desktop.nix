{
  version = "0.8.1";
  addonId = "talysman-firefox@talysman.app";
  src = builtins.fetchurl {
    url = "file:///nix/store/67c36ky7ndwpihbl8bmja773bb1far9s-talysman-firefox.xpi";
    sha256 = "17wn3aaaj4y9wc887mckcryvkall8vfkc41m4mny72669j1x1f5x";
  };
}
