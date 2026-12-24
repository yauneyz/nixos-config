{ ... }:
{
  imports = [
    ./go.nix
    ./python.nix
    ./rust.nix
    ./typescript.nix
    ./clojure.nix
    ./android.nix                     # pinned Android SDK + NDK (non-desktop hosts)
#    ./ml.nix
  ];
}
