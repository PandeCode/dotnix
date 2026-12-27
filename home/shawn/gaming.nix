{
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  inherit (lib.lists) optionals;

  cfg = osConfig.dotnix.profiles.gaming;
in

lib.modules.mkIf cfg.enable {
  programs.mangohud.enable = true;

  # only the colors: the hud keeps its size and see-through background
  stylix.targets.mangohud = {
    fonts.enable = false;
    opacity.enable = false;
  };

  services.linux-wallpaperengine.enable = cfg.wallpaperengine;

  home.packages =
    with pkgs;
    [
      antimicrox
      gamescope
      wine-staging
      winetricks
    ]
    ++ optionals cfg.epic [ heroic ]
    ++ optionals cfg.minecraft [
      (prismlauncher.override {
        jdks = [
          temurin-jre-bin-8
          temurin-jre-bin-17
          temurin-jre-bin-21
          temurin-jre-bin-25
        ];
      })
    ]
    ++ optionals cfg.osu [ osu-lazer-bin ]
    ++ optionals cfg.ps2 [ pcsx2 ]
    ++ optionals cfg.switch [ eden ]
    ++ optionals cfg.wii [
      cemu
      dolphin-emu
    ];
}
