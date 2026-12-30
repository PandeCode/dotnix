# dotnix.wm.<session>: the shared startup commands and binds plus the ones
# only that kind of session gets. wayland/home.nix and x11/home.nix are this
# with their name
session:

{ config, lib, ... }:

let
  inherit (lib.options) mkOption;
  inherit (lib) types;
  inherit (import ./types.nix { inherit lib; }) bind;
in

{
  imports = [ ./shared.nix ];

  options.dotnix.wm.${session} = {
    startup = mkOption {
      type = types.listOf types.str;
      description = "dotnix.wm.startup plus ${session}-only commands.";
    };

    binds = mkOption {
      type = types.listOf bind;
      description = "dotnix.wm.binds plus ${session}-only binds.";
    };
  };

  config.dotnix.wm.${session} = {
    inherit (config.dotnix.wm) startup binds;
  };
}
