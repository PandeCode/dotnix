{ lib, ... }:

let
  inherit (lib.options) mkOption;
  inherit (lib) types;

  inherit (import ./types.nix { inherit lib; }) bind chord;

  action =
    description:
    mkOption {
      type = types.nullOr chord;
      default = null;
      inherit description;
    };

  # focus-left, focus-right, focus-down and focus-up from "focus"
  directional =
    prefix: what:
    lib.attrsets.listToAttrs (
      map (d: lib.attrsets.nameValuePair "${prefix}-${d}" (action "${what} ${d}.")) [
        "left"
        "right"
        "down"
        "up"
      ]
    );

  workspaceMods =
    description:
    mkOption {
      type = types.nullOr (types.listOf types.str);
      default = null;
      example = [ "Super" ];
      inherit description;
    };

  rule = mkOption {
    type = types.listOf types.str;
    default = [ ];
    description = ''Window classes or app ids; "title:<text>" matches a title instead.'';
  };
in

{
  options.dotnix.wm = {
    terminal = mkOption {
      type = types.str;
      default = "xterm";
    };

    shell = mkOption {
      type = types.str;
      default = "bash";
    };

    explorer = mkOption {
      type = types.str;
      default = "xdg-open .";
    };

    startup = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Shell commands run when any window manager starts.";
    };

    binds = mkOption {
      type = types.listOf bind;
      default = [ ];
      description = "Key bindings that run a command, in every window manager.";
    };

    # each window manager maps these to its own command, an action it does
    # not have stays unbound there. down and up go on to the next workspace
    # where there is no window that way
    actions = {
      quit = action "Leave the session without asking." // {
        default = {
          mods = [
            "Super"
            "Shift"
          ];
          key = "q";
        };
      };
      close = action "Close the focused window.";
      fullscreen = action "Toggle fullscreen for the focused window.";
      float = action "Toggle floating for the focused window.";
      narrower = action "Make the focused column or window narrower.";
      wider = action "Make the focused column or window wider.";
      reload = action "Reload the window manager's config.";
    }
    // directional "focus" "Focus the next window"
    // directional "move" "Move the focused window"
    // directional "focus-monitor" "Focus the next monitor"
    // directional "move-to-monitor" "Move the focused window to the next monitor";

    workspaces = {
      focus = workspaceMods "Modifiers that, with a number key from 1 to 9, go to that workspace.";
      move = workspaceMods "Modifiers that, with a number key from 1 to 9, move the focused window to that workspace and follow it.";
    };

    rules = {
      float = rule;
      pin = rule;
      noblur = rule;
      noshadow = rule;
      noborder = rule;

      workspaces = mkOption {
        type = types.attrsOf (types.listOf types.str);
        default = { };
        example = {
          "1" = [ "alacritty" ];
        };
        description = "Workspace name to the windows that open on it.";
      };
    };
  };
}
