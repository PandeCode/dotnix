{
  lib,
  osConfig,
  pkgs,
  ...
}:

lib.modules.mkIf osConfig.dotnix.wayland.enable {
  services = {
    hyprpolkitagent.enable = true;

    swaync = {
      enable = true;
      settings = builtins.fromJSON (builtins.readFile ../../config/swaync/config.json);
    };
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
