{
  inputs,
  lib,
  self,
  ...
}:

{
  imports = [
    ../generic
    ../profiles
    ../services

    # keep-sorted start
    ./mounts.nix
    ./nix.nix
    ./private.nix
    ./secrets.nix
    ./upgrade.nix
    ./users.nix
    # keep-sorted end
  ]
  # the drop-in modules, from the one list in modules/flake
  ++ lib.attrsets.attrValues self.nixosModules
  ++ [
    # keep-sorted start
    inputs.hermes.nixosModules.default
    inputs.home-manager.nixosModules.home-manager
    inputs.nix-index-database.nixosModules.default
    inputs.stylix.nixosModules.stylix
    # keep-sorted end
  ];
}
