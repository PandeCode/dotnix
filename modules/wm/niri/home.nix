{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib.options) mkEnableOption mkOption mkPackageOption;
  inherit (lib.strings)
    concatMapStrings
    concatStringsSep
    hasPrefix
    removePrefix
    ;
  inherit (lib) types;
  inherit (import ../types.nix { inherit lib; })
    actionBinds
    bind
    duplicateBinds
    knownActions
    ;

  cfg = config.dotnix.niri;

  keyName = b: concatStringsSep "+" (b.mods ++ [ b.key ]);

  toBind = b: {
    name = keyName b;
    value = {
      spawn-sh = b.exec;
    }
    // lib.attrsets.optionalAttrs b.locked { _props.allow-when-locked = true; };
  };

  boundActions = actionBinds config.dotnix.wm (
    cfg.actions
    // {
      workspace = n: { focus-workspace = n; };
      move-to-workspace = n: { move-window-to-workspace = n; };
    }
  );

  allBinds = cfg.binds ++ boundActions;

  # "title:<text>" matches the title, anything else the app id
  toMatch =
    entry:
    if hasPrefix "title:" entry then { title = removePrefix "title:" entry; } else { app-id = entry; };

  # nodes that repeat (spawn-sh-at-startup, window-rule, ...) must be
  # ordered children for toKDL
  document = cfg.settings // {
    _children =
      map (cmd: { spawn-sh-at-startup = cmd; }) cfg.startup
      ++ lib.lists.optional (cfg.floating != [ ]) {
        window-rule = {
          _children = map (entry: { match._props = toMatch entry; }) cfg.floating;
          open-floating = true;
        };
      }
      ++ map (rule: { window-rule = rule; }) cfg.windowRules
      ++ map (rule: { layer-rule = rule; }) cfg.layerRules;
  };

  generated = pkgs.writeText "niri-generated.kdl" cfg.kdl;

  # validated before the includes are added: those are live files that do
  # not exist at build time. optional, so a missing one never stops niri
  configFile = pkgs.runCommand "niri-config.kdl" { nativeBuildInputs = [ cfg.package ]; } ''
    niri validate -c ${generated}
    cat ${generated} > $out
    ${concatMapStrings (file: "echo 'include optional=true \"${file}\"' >> $out\n") cfg.includes}
  '';

  # where niri looks for an include: ~ is home, a relative path is next to
  # config.kdl
  includePath =
    file:
    if hasPrefix "~/" file then
      "$HOME/${removePrefix "~/" file}"
    else if hasPrefix "/" file then
      file
    else
      "${config.xdg.configHome}/niri/${file}";

  shaders = lib.attrsets.mapAttrs' (name: file: {
    name = "window-${name}";
    value.custom-shader = builtins.readFile file;
  }) (lib.attrsets.filterAttrs (_: file: file != null) cfg.shaders);
in

{
  imports = [ ../wayland/home.nix ];

  options.dotnix.niri = {
    enable = mkEnableOption "niri's config";

    package = mkPackageOption pkgs "niri" { } // {
      description = "Used to validate the config at build time.";
    };

    settings = mkOption {
      type = types.attrsOf types.anything;
      default = { };
      example = {
        prefer-no-csd = { };
        input.touchpad.tap = { };
        binds."Super+h".focus-column-left = { };
      };
      description = ''
        config.kdl as nix, in home-manager's toKDL shape: a node is an
        attribute, `{ }` is a node without arguments, `_args` and `_props`
        hold arguments and properties.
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

    floating = mkOption {
      type = types.listOf types.str;
      description = "Windows that open floating. Starts as dotnix.wm.rules.float.";
    };

    actions = mkOption {
      type = types.attrsOf (types.attrsOf types.anything);
      example = {
        quit.quit = { };
      };
      description = "The bind node each dotnix.wm action runs in niri; an action missing here stays unbound.";
    };

    windowRules = mkOption {
      type = types.listOf (types.attrsOf types.anything);
      default = [ ];
      description = "window-rule nodes, in order.";
    };

    layerRules = mkOption {
      type = types.listOf (types.attrsOf types.anything);
      default = [ ];
      description = "layer-rule nodes, in order.";
    };

    shaders = lib.attrsets.genAttrs [ "open" "close" "resize" ] (
      name:
      mkOption {
        type = types.nullOr types.path;
        default = null;
        description = "GLSL file for the window-${name} animation.";
      }
    );

    kdl = mkOption {
      type = types.str;
      readOnly = true;
      description = "The generated config, without includes. For reading, not setting.";
    };

    includes = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [ "~/dotnix/config/niri/live.kdl" ];
      description = ''
        Files included at the end of config.kdl. They override the
        generated config and niri reloads them on change, so they are good
        for trying things without a switch. A relative path is next to
        config.kdl. Each one is created empty if missing and left alone
        after that.
      '';
    };
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion = duplicateBinds allBinds == [ ];
        message = "niri: bound more than once: ${lib.strings.concatStringsSep ", " (duplicateBinds allBinds)}";
      }
      (knownActions config.dotnix.wm "niri" cfg.actions)
    ];

    dotnix.niri = {
      kdl = lib.hm.generators.toKDL { escapeBackslashes = true; } document;

      inherit (config.dotnix.wm.wayland) startup binds;
      floating = config.dotnix.wm.rules.float;

      actions = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) (
        {
          quit.quit._props.skip-confirmation = true;
          close.close-window = { };
          fullscreen = {
            _props.repeat = false;
            fullscreen-window = { };
          };
          float = {
            _props.repeat = false;
            toggle-window-floating = { };
          };
          focus-left.focus-column-left = { };
          focus-right.focus-column-right = { };
          focus-down.focus-window-or-workspace-down = { };
          focus-up.focus-window-or-workspace-up = { };
          move-left.consume-or-expel-window-left = { };
          move-right.consume-or-expel-window-right = { };
          move-down.move-window-to-workspace-down._props.focus = true;
          move-up.move-window-to-workspace-up._props.focus = true;
          narrower.set-column-width = "-10%";
          wider.set-column-width = "+10%";
          # niri reloads on its own when the file changes, load-config-file
          # is not a bind action but niri msg has it
          reload.spawn = [
            "niri"
            "msg"
            "action"
            "load-config-file"
          ];
        }
        // lib.attrsets.mergeAttrsList (
          map
            (d: {
              "focus-monitor-${d}"."focus-monitor-${d}" = { };
              "move-to-monitor-${d}"."move-column-to-monitor-${d}" = { };
            })
            [
              "left"
              "right"
              "down"
              "up"
            ]
        )
      );

      settings = lib.modules.mkMerge [
        {
          binds = lib.attrsets.listToAttrs (
            map toBind cfg.binds
            ++ map (b: {
              name = keyName b;
              value = b.command;
            }) boundActions
          );
        }
        (lib.modules.mkIf (shaders != { }) { animations = shaders; })
      ];
    };

    xdg.configFile."niri/config.kdl".source = configFile;

    # an empty file to write into, never overwritten once there
    home.activation.niriIncludes = lib.hm.dag.entryAfter [ "writeBoundary" ] (
      concatMapStrings (file: ''
        if [ ! -e "${includePath file}" ]; then
          run mkdir -p "$(dirname "${includePath file}")"
          run touch "${includePath file}"
        fi
      '') cfg.includes
    );
  };
}
