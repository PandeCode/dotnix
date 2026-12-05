# extension shortcuts on keys the browsers keep for themselves, set by
# home/shawn/browsers.nix while the browsers are closed. other flakes add
# their own extensions' keys here
{ lib, ... }:

let
  inherit (lib.options) mkOption;
  inherit (lib) types;
in

{
  options.dotnix.browsers.shortcuts = mkOption {
    type = types.listOf (
      types.submodule {
        options = {
          command = mkOption {
            type = types.str;
            description = "The command's name in the extension's manifest.";
          };

          key = mkOption {
            type = types.str;
            example = "Alt+D";
            description = "The key, in the form both browsers write it.";
          };

          firefox = mkOption {
            type = types.str;
            description = "The extension's id in firefox.";
          };

          chromium = mkOption {
            type = types.str;
            description = "The extension's id in chromium.";
          };
        };
      }
    );
    default = [ ];
  };
}
