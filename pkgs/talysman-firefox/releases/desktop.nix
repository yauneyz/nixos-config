{
  version = "0.9.0";
  addonId = "talysman-firefox@talysman.app";
  src = builtins.fetchurl {
    url = "file:///nix/store/ziw8q73fhmxlk13xap3df9b3xi7690mk-talysman-firefox.xpi";
    sha256 = "1mvk6ndf729mdajigg4p1vvsa6qvjsj3l74dnh2c0kyvppa88hns";
  };
}
