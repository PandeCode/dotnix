{
  config,
  lib,
  osConfig,
  ...
}:

let
  enum = name: { _enum = name; };

  p = config.dotnix.theme.palette;

  # "#rrggbb" as rill takes it, 0 to 255 each
  rgb =
    hex:
    let
      channel = start: lib.trivial.fromHexString (lib.strings.substring start 2 hex);
    in
    {
      r = channel 1;
      g = channel 3;
      b = channel 5;
      a = 1.0;
    };

  super = {
    mod4 = true;
  };

  key = modifiers: key: action: { inherit key modifiers action; };
in

lib.modules.mkIf osConfig.dotnix.river.enable {
  dotnix.river = {
    enable = true;

    startup = [ "notify-send kazuha 'Welcome to rill'" ];

    settings = {
      vertical_gap = 9;
      horizontal_gap = 9;
      default_window_width = 0.5;
      # never, always, or single (only when it is the only window)
      center_focused_window = enum "always";
      no_csd = true;
      animation_duration = 200;
      dynamic_workspaces = true;

      border = {
        width = 3;
        focused_color = rgb p.accent;
        unfocused_color = rgb p.dim;
      };

      cursor = null;

      pointer_bindings = [
        {
          button = enum "left";
          modifiers = super;
          action = enum "move_window";
        }
        {
          button = enum "right";
          modifiers = super;
          action = enum "resize_window";
        }
      ];
    };

    # xkbcommon keysym names; mod4 is super
    # the rest are dotnix.wm.actions, in wm.nix
    keybindings = [
      (key super "F11" (enum "toggle_passthrough"))
      (key super "BackSpace" { set_window_width = 0.5; })
      (key super "grave" (enum "focus_workspace_previous"))
    ];
  };
}
