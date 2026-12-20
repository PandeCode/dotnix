# desktop mode on the deck: the panel the right way up, touch on
# it, an on-screen keyboard, and steam in the background so the controller
# works as a mouse
{
  config,
  lib,
  pkgs,
  ...
}:

let
  # steam's desktop layout types and moves the mouse through XTest, which
  # only reaches xwayland windows; extest turns that into uinput for niri.
  # gaming mode runs without it, gamescope takes steam's input as it is
  steam = "${pkgs.coreutils}/bin/env LD_PRELOAD=${pkgs.extest}/lib/libextest.so ${lib.meta.getExe config.programs.steam.package}";
in

{
  home-manager.users.${config.dotnix.user} = {
    home.packages = [ pkgs.wvkbd ];

    # a service rather than a startup line: steam started by niri at login
    # died without a trace, this one logs to the journal and comes back
    systemd.user.services.steam-desktop = {
      Unit = {
        Description = "steam in the background for desktop mode";
        PartOf = [ "niri.service" ];
        After = [ "niri.service" ];
      };
      Service = {
        ExecStart = "${steam} -silent";
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install.WantedBy = [ "niri.service" ];
    };

    dotnix.niri = {
      startup = [
        "wvkbd-mobintl --hidden"
      ];

      # steam's desktop controller layout maps the back buttons to these:
      # L4 shows or hides wvkbd (SIGRTMIN), R4 brings up the steam window.
      # super ctrl o is clipocr everywhere, so the keyboard takes shift too
      binds = [
        {
          mods = [
            "Super"
            "Ctrl"
            "Shift"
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
          exec = "${steam} steam://open/main";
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
