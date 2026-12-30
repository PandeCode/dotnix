{ lib }:

let
  inherit (lib.options) mkOption;
  inherit (lib) types;

  chordOptions = {
    mods = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [
        "Super"
        "Shift"
      ];
    };
    key = mkOption {
      type = types.str;
      example = "Return";
    };
  };
in

{
  directions = [
    "left"
    "right"
    "down"
    "up"
  ];

  # an assertion that no key is bound twice in one window manager
  uniqueBinds =
    name: binds:
    let
      combo =
        b: lib.strings.concatStringsSep "+" (lib.lists.sort lib.trivial.lessThan b.mods ++ [ b.key ]);
      combos = map combo binds;
      twice = lib.lists.unique (lib.lists.filter (c: lib.lists.count (x: x == c) combos > 1) combos);
    in
    {
      assertion = twice == [ ];
      message = "${name}: bound more than once: ${lib.strings.concatStringsSep ", " twice}";
    };

  # dotnix.wm.actions and .workspaces as the binds of one window manager.
  # commands holds what that window manager runs for each action it has,
  # and for workspace and move-to-workspace a function of the number; the
  # rest stay unbound
  actionBinds =
    wm: commands:
    let
      named = lib.attrsets.filterAttrs (name: keys: keys != null && commands ? ${name}) wm.actions;
      numbered =
        name: mods:
        lib.lists.optionals (mods != null && commands ? ${name}) (
          map (n: {
            inherit mods;
            key = toString n;
            command = commands.${name} n;
          }) (lib.lists.range 1 9)
        );
    in
    lib.attrsets.mapAttrsToList (name: keys: {
      inherit (keys) mods key;
      command = commands.${name};
    }) named
    ++ numbered "workspace" wm.workspaces.focus
    ++ numbered "move-to-workspace" wm.workspaces.move;

  # an assertion that every action a window manager maps is one of
  # dotnix.wm.actions, actionBinds would skip a misspelled one without a word
  knownActions =
    wm: name: commands:
    let
      unknown = lib.lists.subtractLists (lib.attrsets.attrNames wm.actions) (
        lib.attrsets.attrNames commands
      );
    in
    {
      assertion = unknown == [ ];
      message = "${name}: dotnix.${name}.actions has names that are not dotnix.wm.actions: ${lib.strings.concatStringsSep ", " unknown}";
    };

  # keys without a command, for dotnix.wm.actions
  chord = types.submodule { options = chordOptions; };

  bind = types.submodule {
    options = chordOptions // {
      exec = mkOption {
        type = types.str;
        description = "Shell command to run.";
      };
      locked = mkOption {
        type = types.bool;
        default = false;
        description = "Also works while the screen is locked (media and brightness keys).";
      };
    };
  };
}
