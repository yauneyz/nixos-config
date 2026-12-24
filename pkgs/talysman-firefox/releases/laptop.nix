{
  version = "0.10.0";
  addonId = "talysman-firefox@talysman.app";
  src = builtins.fetchurl {
    url = "file:///nix/store/ync9awnjl9zyq480xgimkzq9rdyp2bq6-talysman-firefox.xpi";
    sha256 = "1ll6x711zlbacbjafrwl8vihm9xdz64lhp2ila4bs741mawsmjac";
  };
}
