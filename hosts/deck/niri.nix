# desktop mode on the deck: the portrait panel turned to landscape, touch on
# it, an on-screen keyboard, and steam in the background so the controller
# works as a mouse
{
  config,
  lib,
  pkgs,
  ...
}:

{
  home-manager.users.${config.dotnix.user} = {
    home.packages = [ pkgs.wvkbd ];

    dotnix.niri = {
      startup = [
        "steam -silent"
        "wvkbd-mobintl --hidden"
      ];

      # map a back button to this in steam's desktop controller layout.
      # SIGRTMIN shows or hides wvkbd
      binds = [
        {
          mods = [
            "Super"
            "Ctrl"
          ];
          key = "o";
          exec = "pkill -RTMIN wvkbd-mobintl";
        }
      ];

      settings = {
        # the panel is 800x1280 portrait; kazuha's eDP-1 mode stays out
        output = lib.modules.mkForce {
          _args = [ "eDP-1" ];
          transform = "270";
        };

        input.touch.map-to-output = "eDP-1";
      };
    };
  };
}
