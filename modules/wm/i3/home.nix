{ config, lib, ... }:

let
  inherit (lib.options) mkEnableOption mkOption;
  inherit (lib) types;
  inherit (import ../types.nix { inherit lib; })
    actionBinds
    bind
    duplicateBinds
    knownActions
    ;

  cfg = config.dotnix.i3;
  inherit (config.dotnix.wm) rules;

  modifier = {
    Super = "Mod4";
    Alt = "Mod1";
    Shift = "Shift";
    Ctrl = "Ctrl";
  };

  keyName =
    b:
    lib.strings.concatStringsSep "+" (
      map (m: modifier.${m} or (throw "i3: unknown modifier ${m}")) b.mods ++ [ b.key ]
    );

  toKeybinding = b: {
    name = keyName b;
    value = "exec --no-startup-id ${b.exec}";
  };

  boundActions = actionBinds config.dotnix.wm (
    cfg.actions
    // {
      workspace = n: "workspace number ${toString n}";
      # follow the window, as niri does. on an empty workspace the criteria
      # match nothing, so the key does nothing there either
      move-to-workspace =
        n: ''[con_id="__focused__"] move container to workspace number ${toString n}, focus'';
    }
  );

  allBinds = cfg.binds ++ boundActions;

  # "title:<text>" matches the title, anything else the class
  toCriteria =
    entry:
    if lib.strings.hasPrefix "title:" entry then
      { title = lib.strings.removePrefix "title:" entry; }
    else
      { class = entry; };

  commandFor =
    command: entries:
    map (entry: {
      inherit command;
      criteria = toCriteria entry;
    }) entries;
in

{
  imports = [ ../x11/home.nix ];

  options.dotnix.i3 = {
    enable = mkEnableOption "i3 from the shared wm declaration";

    startup = mkOption {
      type = types.listOf types.str;
      description = "Shell commands at startup. Starts as dotnix.wm.x11.startup.";
    };

    binds = mkOption {
      type = types.listOf bind;
      description = "Binds that run a command. Starts as dotnix.wm.x11.binds.";
    };

    actions = mkOption {
      type = types.attrsOf types.str;
      example = {
        focus-left = "focus left";
      };
      description = "The i3 command each dotnix.wm action runs; an action missing here stays unbound.";
    };

    assignWorkspaces = mkEnableOption "moving windows to the workspaces in dotnix.wm.rules.workspaces";
  };

  config = lib.modules.mkIf cfg.enable {
    dotnix.i3 = {
      inherit (config.dotnix.wm.x11) startup binds;

      actions = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) (
        {
          quit = "exit";
          close = "kill";
          fullscreen = "fullscreen toggle";
          float = "floating toggle";
          narrower = "resize shrink width 10 px or 10 ppt";
          wider = "resize grow width 10 px or 10 ppt";
          reload = "reload";
        }
        // lib.attrsets.mergeAttrsList (
          map
            (d: {
              "focus-${d}" = "focus ${d}";
              "move-${d}" = "move ${d}";
              "focus-monitor-${d}" = "focus output ${d}";
              "move-to-monitor-${d}" = "move container to output ${d}";
            })
            [
              "left"
              "right"
              "down"
              "up"
            ]
        )
      );
    };

    assertions = [
      {
        assertion = duplicateBinds allBinds == [ ];
        message = "i3: bound more than once: ${lib.strings.concatStringsSep ", " (duplicateBinds allBinds)}";
      }
      (knownActions config.dotnix.wm "i3" cfg.actions)
    ];

    xsession.windowManager.i3 = {
      enable = true;

      config = {
        inherit (config.dotnix.wm) terminal;

        # focus stops at the edge of a container instead of wrapping around,
        # as in niri, so i3ctl.sh sees that it did not move
        focus.wrapping = "no";

        # these replace i3's defaults; dotnix.wm.actions.quit is set unless
        # turned off, so a way out stays
        keybindings = lib.attrsets.listToAttrs (
          map toKeybinding cfg.binds
          ++ map (b: {
            name = keyName b;
            value = b.command;
          }) boundActions
        );

        startup = map (command: {
          inherit command;
          notification = false;
        }) cfg.startup;

        floating.criteria = map toCriteria rules.float;

        window.commands = commandFor "sticky enable" rules.pin ++ commandFor "border none" rules.noborder;

        assigns = lib.modules.mkIf cfg.assignWorkspaces (
          lib.attrsets.mapAttrs (_: map toCriteria) rules.workspaces
        );
      };
    };
  };
}
