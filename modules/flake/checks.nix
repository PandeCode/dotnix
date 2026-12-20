# hosts are checked by `nix flake check` itself (it evaluates every
# nixosConfiguration). these check the rest: formatting, and that each
# drop-in module works alone, with nothing else from this repo
{ pkgs, inputs }:

let
  inherit (inputs) self;
  inherit (pkgs) lib;
  inherit (pkgs.stdenv.hostPlatform) system;

  nixos =
    module:
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        module
        {
          nixpkgs.hostPlatform = system;
          boot.loader.grub.enable = false;
          fileSystems."/" = {
            device = "none";
            fsType = "tmpfs";
          };
          system.stateVersion = "26.05";
        }
      ];
    }).config;

  home =
    module:
    (import "${inputs.home-manager}/modules" {
      inherit pkgs;
      configuration = {
        imports = [ module ];
        home = {
          username = "friend";
          homeDirectory = "/home/friend";
          stateVersion = "26.05";
        };
      };
    }).config;

  inherit (lib.strings) hasInfix;

  niri = {
    nixos = nixos {
      imports = [ self.nixosModules.niri ];
      dotnix.niri.enable = true;
    };

    home = home {
      imports = [ self.homeModules.niri ];
      dotnix = {
        wm = {
          binds = [
            {
              mods = [ "Super" ];
              key = "Return";
              exec = "foot";
            }
          ];
          actions.close = {
            mods = [ "Alt" ];
            key = "F4";
          };
          rules.float = [ "title:Picture-in-picture" ];
        };
        niri = {
          enable = true;
          includes = [ "~/live.kdl" ];
        };
      };
    };
  };

  river = {
    nixos = nixos {
      imports = [ self.nixosModules.river ];
      dotnix.river.enable = true;
    };

    home = home {
      imports = [ self.homeModules.river ];
      dotnix = {
        wm.binds = [
          {
            mods = [
              "Super"
              "Shift"
            ];
            key = "Return";
            exec = "foot";
          }
        ];
        wm.actions.close = {
          mods = [ "Alt" ];
          key = "F4";
        };
        river = {
          enable = true;
          # a friend without the nixbuilds overlay sets the package
          package = pkgs.writeShellScriptBin "rill" "";
          settings.center_focused_window._enum = "always";
        };
      };
    };
  };

  i3 = {
    nixos = nixos {
      imports = [ self.nixosModules.i3 ];
      dotnix.i3.enable = true;
    };

    home = home {
      imports = [ self.homeModules.i3 ];
      dotnix = {
        wm = {
          binds = [
            {
              mods = [ "Super" ];
              key = "Return";
              exec = "foot";
            }
          ];
          actions.close = {
            mods = [ "Alt" ];
            key = "F4";
          };
          rules = {
            float = [ "title:Picture-in-picture" ];
            pin = [ "feh" ];
            workspaces."2" = [ "firefox" ];
          };
        };
        i3.enable = true;
      };
    };
  };

  amd = nixos {
    imports = [ self.nixosModules.amd ];
    dotnix.hardware.amd = {
      enable = true;
      # rocm is x86_64 only
      rocm.enable = pkgs.stdenv.hostPlatform.isx86_64;
    };
  };

  nvidia = nixos {
    imports = [ self.nixosModules.nvidia ];
    nixpkgs.config.allowUnfree = true;
    dotnix.hardware.nvidia = {
      enable = true;
      prime = {
        enable = true;
        intelBusId = "PCI:0:2:0";
        nvidiaBusId = "PCI:1:0:0";
      };
      syncSpecialisation = true;
    };
  };

  wm = home {
    imports = [ self.homeModules.wm ];
    dotnix.wm.terminal = "foot";
  };
in

{
  formatting = self.formatter.${system}.check self;
}
# window managers are linux only
// lib.attrsets.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  drop-in-i3 =
    let
      inherit (i3.home.xsession.windowManager.i3) config;
    in
    assert lib.asserts.assertMsg i3.nixos.services.xserver.windowManager.i3.enable
      "i3: session not enabled";
    assert lib.asserts.assertMsg i3.nixos.services.xserver.enable "i3: x11 not enabled";
    assert lib.asserts.assertMsg (
      config.keybindings."Mod4+Return" == "exec --no-startup-id foot"
    ) "i3: bind from dotnix.wm missing";
    assert lib.asserts.assertMsg (
      config.keybindings."Mod1+F4" == "kill"
    ) "i3: action from dotnix.wm missing";
    assert lib.asserts.assertMsg (config.keybindings."Mod4+Shift+q" == "exit") "i3: no way out";
    assert lib.asserts.assertMsg (lib.lists.elem {
      title = "Picture-in-picture";
    } config.floating.criteria) "i3: floating rule from dotnix.wm missing";
    assert lib.asserts.assertMsg (lib.lists.any (
      c: c.command == "sticky enable" && c.criteria.class or "" == "feh"
    ) config.window.commands) "i3: sticky rule from dotnix.wm missing";
    assert lib.asserts.assertMsg (
      config.assigns == { }
    ) "i3: workspaces assigned without assignWorkspaces";
    pkgs.runCommandLocal "drop-in-i3" { } "touch $out";

  drop-in-niri =
    assert lib.asserts.assertMsg niri.nixos.programs.niri.enable "niri: session not enabled";
    assert lib.asserts.assertMsg niri.nixos.dotnix.wayland.enable "niri: wayland basics not enabled";
    assert lib.asserts.assertMsg (hasInfix ''
      Super+Return {
      		spawn-sh "foot"'' niri.home.dotnix.niri.kdl) "niri: bind from dotnix.wm missing";
    assert lib.asserts.assertMsg (hasInfix ''
      Alt+F4 {
      		close-window'' niri.home.dotnix.niri.kdl) "niri: action from dotnix.wm missing";
    assert lib.asserts.assertMsg (hasInfix ''
      Super+Shift+q {
      		quit skip-confirmation=true'' niri.home.dotnix.niri.kdl) "niri: no way out";
    assert lib.asserts.assertMsg
      (hasInfix ''match title="Picture-in-picture"'' niri.home.dotnix.niri.kdl)
      "niri: floating rule from dotnix.wm missing";
    assert lib.asserts.assertMsg (
      niri.home.xdg.configFile ? "niri/config.kdl"
    ) "niri: config.kdl not written";
    pkgs.runCommandLocal "drop-in-niri" { } "touch $out";

  drop-in-river =
    assert lib.asserts.assertMsg (lib.lists.elem "river" (
      map (p: p.pname or "") river.nixos.services.displayManager.sessionPackages
    )) "river: session not registered";
    assert lib.asserts.assertMsg river.nixos.dotnix.wayland.enable "river: wayland basics not enabled";
    assert lib.asserts.assertMsg
      (hasInfix ''.key = "Return", .modifiers = .{ .mod4 = true, .shift = true, }'' river.home.dotnix.river.zon)
      "river: bind from dotnix.wm missing";
    assert lib.asserts.assertMsg
      (hasInfix ''.action = .close_window, .key = "F4", .modifiers = .{ .mod1 = true, }'' river.home.dotnix.river.zon)
      "river: action from dotnix.wm missing";
    assert lib.asserts.assertMsg
      (hasInfix ''.action = .exit, .key = "q", .modifiers = .{ .mod4 = true, .shift = true, }'' river.home.dotnix.river.zon)
      "river: no way out";
    assert lib.asserts.assertMsg
      (hasInfix ".center_focused_window = .always" river.home.dotnix.river.zon)
      "river: enum not written";
    assert lib.asserts.assertMsg (river.home.xdg.configFile ? "river/init") "river: init not written";
    pkgs.runCommandLocal "drop-in-river" { } "touch $out";

  drop-in-amd =
    assert lib.asserts.assertMsg amd.hardware.graphics.enable32Bit "amd: 32-bit graphics not enabled";
    assert lib.asserts.assertMsg amd.services.lact.enable "amd: lact not enabled";
    assert lib.asserts.assertMsg (
      lib.lists.any (hasInfix "/opt/rocm") amd.systemd.tmpfiles.rules
      == amd.dotnix.hardware.amd.rocm.enable
    ) "amd: /opt/rocm linked when it should not be, or not linked";
    pkgs.runCommandLocal "drop-in-amd" { } "touch $out";

  drop-in-nvidia =
    let
      sync = nvidia.specialisation.nvidia-sync.configuration.hardware.nvidia.prime;
    in
    assert lib.asserts.assertMsg nvidia.hardware.nvidia.prime.offload.enable
      "nvidia: offload not the default";
    assert lib.asserts.assertMsg (
      sync.sync.enable && !sync.offload.enable
    ) "nvidia: nvidia-sync entry does not sync";
    assert lib.asserts.assertMsg (lib.lists.elem "nvidia" nvidia.services.xserver.videoDrivers)
      "nvidia: driver not loaded";
    pkgs.runCommandLocal "drop-in-nvidia" { } "touch $out";

  drop-in-wm =
    assert lib.asserts.assertMsg (wm.dotnix.wm.terminal == "foot") "wm: declaration not readable";
    pkgs.runCommandLocal "drop-in-wm" { } "touch $out";
}
