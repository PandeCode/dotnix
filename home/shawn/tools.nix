{
  lib,
  osConfig,
  pkgs,
  self,
  ...
}:

let
  inherit (self.packages.${pkgs.stdenv.hostPlatform.system}) c-tools scripts;

  tool =
    name: runtimeInputs:
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      text = builtins.readFile ./scripts/${name}.sh;
    };
in

lib.modules.mkIf osConfig.dotnix.profiles.desktop.enable {
  home.packages = with pkgs; [
    c-tools
    scripts

    (tool "clipocr" [
      coreutils
      grim
      libnotify
      maim
      scripts
      slurp
      (tesseract.override { enableLanguages = [ "eng" ]; })
    ])

    (tool "cliptrans" [
      libnotify
      scripts
      translate-shell
    ])

    (tool "display-scale" [
      gawk
      jq
      wlr-randr
      xrandr
    ])

    (tool "lock" [
      hyprlock
      i3lock
      procps
      scripts
    ])

    (tool "record" [
      coreutils
      ffmpeg
      gawk
      jq
      libnotify
      procps
      slop
      slurp
      wf-recorder
      wl-clipboard
      wlr-randr
      xclip
      xdpyinfo
    ])

    (tool "screenshot" [
      coreutils
      grim
      libnotify
      maim
      slurp
      wl-clipboard
      xclip
    ])

    (tool "touchpad" [
      coreutils
      libnotify
      systemd
    ])
  ];
}
