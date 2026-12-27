{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  mod = "Mod4";

  p = config.dotnix.theme.palette;
  font = config.stylix.fonts.sansSerif.name;

  statusHeader = ''
    [theme.overrides]
    idle_bg = "${p.bg}"
    idle_fg = "${p.text}"
    good_bg = "${p.bg}"
    good_fg = "${p.ok}"
    warning_bg = "${p.bg}"
    warning_fg = "${p.warn}"
    critical_bg = "${p.bg}"
    critical_fg = "${p.error}"
    info_bg = "${p.bg}"
    info_fg = "${p.info}"
    alternating_tint_bg = "${p.surface}"
    alternating_tint_fg = "${p.text}"
    separator_bg = "${p.bg}"

    [icons]
    icons            = "awesome6"
    [icons.overrides]
    ban              = "\uf05e" # fa-ban
    wifi             = "\uf1eb" # fa-wifi
    signal           = "\uf012" # fa-signal
    exchange         = "\uf362" # fa-exchange-alt
    tachometer       = "\uf0e4" # fa-tachometer
    volume_empty     = "\ue04e" # volume_mute
    volume_full      = "\ue050" # volume_up
    volume_half      = "\ue04d" # volume_down
    volume_muted     = "\ue04f" # volume_off
    microphone_full  = "\ue029" # mic
    microphone_half  = "\ue029" # mic
    microphone_empty = "\ue02a" # mic_none
    microphone_muted = "\ue02b" # mic_off
  '';
in

lib.modules.mkIf osConfig.dotnix.i3.enable {
  dotnix.i3 = {
    enable = true;

    # i3ctl.sh moves on to the next workspace at the edge, as niri does
    actions = {
      focus-left = "exec i3ctl.sh focus_l";
      focus-right = "exec i3ctl.sh focus_r";
      focus-down = "exec i3ctl.sh focus_d";
      focus-up = "exec i3ctl.sh focus_u";
      move-down = "exec i3ctl.sh move_d";
      move-up = "exec i3ctl.sh move_u";
    };
  };

  xdg.configFile."i3status-rs/xconfig.toml".text = lib.strings.concatStringsSep "\n" [
    statusHeader
    (builtins.readFile ../../config/i3status-rs/xconfig.toml)
    (builtins.readFile ../../config/i3status-rs/config.toml)
  ];

  xsession.windowManager.i3 = {
    extraConfig = ''
      for_window [class="feh"] floating enable, sticky enable, border pixel 0, move absolute position 1220 px 20 px
      for_window [class="Pqiv"] floating enable, sticky enable, border pixel 0, move absolute position 0 px 0 px

      for_window [title="Picture-in-Picture"] \
        floating enable, \
        sticky enable, \
        border none, \
        resize set width 480 px height 270 px, \
        move position 1440 px 24 px
    '';

    config = {
      modifier = mod;
      window.titlebar = false;

      # stylix draws it in base0D, the function blue
      colors.focused = {
        border = lib.modules.mkForce p.accent;
        childBorder = lib.modules.mkForce p.accent;
      };

      gaps = {
        smartBorders = "on";
        smartGaps = true;

        inner = 8;
        outer = 4;
        top = 4;
        bottom = 6;
        left = 8;
        right = 8;
      };

      bars = [
        {
          mode = "dock";
          hiddenState = "hide";
          position = "top";
          workspaceButtons = true;
          workspaceNumbers = true;
          statusCommand = "${lib.meta.getExe pkgs.i3status-rust} ~/.config/i3status-rs/xconfig.toml";
          fonts = {
            names = [
              font
              "monospace"
            ];
            size = config.stylix.fonts.sizes.applications * 1.0;
          };
          colors = {
            background = p.bg;
            statusline = p.text;
            separator = p.dim;

            focusedWorkspace = {
              border = p.accent;
              background = p.accent;
              text = p.bg;
            };
            activeWorkspace = {
              border = p.dim;
              background = p.raised;
              text = p.text;
            };
            inactiveWorkspace = {
              border = p.raised;
              background = p.surface;
              text = p.muted;
            };
            urgentWorkspace = {
              border = p.error;
              background = p.error;
              text = p.bg;
            };
            bindingMode = {
              border = p.keyword;
              background = p.keyword;
              text = p.bg;
            };
          };
        }
      ];

      # the rest are dotnix.wm.actions, in wm.nix
      keybindings = {
        "${mod}+Ctrl+f" = "fullscreen toggle";

        "${mod}+Ctrl+j" = "resize grow height 10 px or 10 ppt";
        "${mod}+Ctrl+k" = "resize shrink height 10 px or 10 ppt";

        "${mod}+Ctrl+p" =
          "floating enable, sticky enable, resize set width 640 px height 360 px, move position 80 px 80 px, border none";
      };
    };
  };
}
