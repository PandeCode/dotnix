# needs toZON (nixutils.lib.toZON): the flake exports this module with it
# applied
{ toZON }:

{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib.options) mkEnableOption mkOption mkPackageOption;
  inherit (lib) types;
  inherit (import ../types.nix { inherit lib; })
    actionBinds
    bind
    duplicateBinds
    knownActions
    ;

  cfg = config.dotnix.river;

  modifier = {
    Super = "mod4";
    Alt = "mod1";
    Shift = "shift";
    Ctrl = "ctrl";
  };

  toKeybinding = b: action: {
    inherit (b) key;
    inherit action;
    modifiers = lib.attrsets.genAttrs (map (
      m: modifier.${m} or (throw "river: unknown modifier ${m}")
    ) b.mods) (_: true);
  };

  enum = name: { _enum = name; };

  boundActions = actionBinds config.dotnix.wm (
    cfg.actions
    // {
      workspace = n: { focus_workspace_number = n; };
      move-to-workspace = n: { move_window_to_workspace_number = n; };
    }
  );

  allBinds = cfg.binds ++ boundActions;

  document = cfg.settings // {
    spawn_at_startup = map (cmd: [
      "sh"
      "-c"
      cmd
    ]) cfg.startup;
    keybindings =
      map (
        b:
        toKeybinding b {
          spawn = [
            "sh"
            "-c"
            b.exec
          ];
        }
      ) cfg.binds
      ++ map (b: toKeybinding b b.command) boundActions
      ++ cfg.keybindings;
  };

  # zig fmt fails on anything that is not valid ZON
  configFile =
    pkgs.runCommandLocal "rill-config.zon"
      {
        nativeBuildInputs = [ pkgs.zig ];
        inherit (cfg) zon;
        passAsFile = [ "zon" ];
      }
      ''
        cp $zonPath config.zon
        ZIG_GLOBAL_CACHE_DIR=$TMPDIR zig fmt config.zon
        cp config.zon $out
      '';
in

{
  key = "dotnix#wm/river/home";

  imports = [ ../wayland/home.nix ];

  options.dotnix.river = {
    enable = mkEnableOption "rill in river";

    package = mkPackageOption pkgs "rill" { } // {
      description = "rill, from the nixbuilds overlay unless set.";
    };

    settings = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      example = {
        vertical_gap = 9;
        center_focused_window._enum = "always";
      };
      description = ''
        rill's config.zon as nix, converted with toZON. `{ _enum = "x"; }`
        writes the enum literal `.x`.
      '';
    };

    startup = mkOption {
      type = types.listOf types.str;
      description = "Shell commands at startup. Starts as dotnix.wm.wayland.startup.";
    };

    binds = mkOption {
      type = types.listOf bind;
      description = "Binds that run a command. Starts as dotnix.wm.wayland.binds.";
    };

    actions = mkOption {
      type = types.attrsOf types.anything;
      example = {
        quit._enum = "exit";
      };
      description = "The rill action each dotnix.wm action runs; an action missing here stays unbound.";
    };

    keybindings = mkOption {
      type = types.listOf (types.attrsOf types.anything);
      default = [ ];
      description = "rill keybindings with rill actions, after the command binds and dotnix.wm.actions.";
    };

    zon = mkOption {
      type = types.str;
      readOnly = true;
      description = "The generated config.zon. For reading, not setting.";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion = duplicateBinds allBinds == [ ];
        message = "river: bound more than once: ${lib.strings.concatStringsSep ", " (duplicateBinds allBinds)}";
      }
      (knownActions config.dotnix.wm "river" cfg.actions)
    ];

    dotnix.river = {
      zon = toZON document;
      inherit (config.dotnix.wm.wayland) startup binds;

      # focus-monitor and move-to-monitor are not mapped, they stay unbound
      actions = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) {
        quit = enum "exit";
        close = enum "close_window";
        fullscreen = enum "toggle_fullscreen";
        float = enum "toggle_workspace_floating";
        focus-left = enum "focus_window_left";
        focus-right = enum "focus_window_right";
        focus-down = enum "focus_workspace_below";
        focus-up = enum "focus_workspace_above";
        move-left = enum "move_window_left";
        move-right = enum "move_window_right";
        move-down = enum "move_window_to_workspace_below";
        move-up = enum "move_window_to_workspace_above";
        narrower.adjust_window_width = -0.1;
        wider.adjust_window_width = 0.1;
        reload = enum "reload_config";
      };
    };

    home.packages = [ cfg.package ];

    xdg.configFile = {
      "river/init" = {
        executable = true;
        text = ''
          #!/bin/sh
          exec ${lib.meta.getExe cfg.package}
        '';
      };

      "rill/config.zon".source = configFile;
    };
  };
}
