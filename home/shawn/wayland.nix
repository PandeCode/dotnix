{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  # wl-paste runs one store at a time and waits for it, so an app that offers
  # a copy and never sends it would stop the history for good. timeout drops
  # that one copy instead
  historyOf = type: {
    Unit = {
      Description = "clipboard history, ${type}";
      ConditionEnvironment = "WAYLAND_DISPLAY";
      PartOf = [ config.wayland.systemd.target ];
      After = [ config.wayland.systemd.target ];
    };
    Service = {
      ExecStart = "${lib.meta.getExe' pkgs.wl-clipboard "wl-paste"} --type ${type} --watch ${lib.meta.getExe' pkgs.coreutils "timeout"} 5 ${lib.meta.getExe pkgs.cliphist} store";
      Restart = "on-failure";
      RestartSec = 1;
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
in

lib.modules.mkIf osConfig.dotnix.wayland.enable {
  services = {
    hyprpolkitagent.enable = true;

    swaync = {
      enable = true;
      settings = builtins.fromJSON (builtins.readFile ../../config/swaync/config.json);
    };
  };

  systemd.user.services = {
    cliphist-text = historyOf "text";
    cliphist-image = historyOf "image";
  };

  xdg.configFile = {
    "sunsetr/sunsetr.toml".source = ../../config/sunsetr/sunsetr.toml;
    "sunsetr/presets/day/sunsetr.toml".source = ../../config/sunsetr/presets/day/sunsetr.toml;
  };

  home.packages = with pkgs; [
    awww
    cliphist
    gowall
    grim
    hyprpicker
    slurp
    sunsetr
    swaybg
    wayvnc
    wdisplays
    wev
    wl-clipboard
    wlprop
    wmctrl
    woomer
    xdg-utils
  ];
}
