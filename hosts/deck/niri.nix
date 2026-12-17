# desktop mode on the deck: the panel the right way up, touch on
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
        # gaming mode's steam is still being killed when niri starts, and a
        # second steam hands its args to the dying one and exits with it
        "while pgrep -u $USER -x steam >/dev/null; do sleep 1; done; exec steam -silent"
        "wvkbd-mobintl --hidden"
      ];

      # steam's desktop controller layout maps the back buttons to these:
      # L4 shows or hides wvkbd (SIGRTMIN), R4 brings up the steam window
      binds = [
        {
          mods = [
            "Super"
            "Ctrl"
          ];
          key = "o";
          exec = "pkill -RTMIN wvkbd-mobintl";
        }
        {
          mods = [
            "Super"
            "Ctrl"
          ];
          key = "s";
          exec = "steam steam://open/main";
        }
      ];

      settings = {
        # niri already shows the 800x1280 portrait panel upright, a turn of
        # our own would add to it; kazuha's eDP-1 mode stays out
        output = lib.modules.mkForce {
          _args = [ "eDP-1" ];
          transform = "normal";
        };

        input.touch.map-to-output = "eDP-1";
      };
    };
  };
}
