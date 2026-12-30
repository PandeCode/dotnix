{ lib, self, ... }:

{
  # the drop-in modules, from the one list in modules/flake
  imports = lib.attrsets.attrValues self.homeModules ++ [
    # keep-sorted start
    ./browsers.nix
    ./modes.nix
    ./theme.nix
    # keep-sorted end
  ];
}
