# Steam Deck OLED: steam's gaming mode at boot, niri for desktop mode
{
  config,
  inputs,
  lib,
  ...
}:

{
  imports = [
    ./disko.nix
    ./hardware.nix
    ./niri.nix
    inputs.disko.nixosModules.disko
    inputs.jovian.nixosModules.default
  ];

  dotnix = {
    user = "shawn";

    profiles = {
      base.enable = true;
      desktop.enable = true;
      gaming = {
        enable = true;
        epic = true;
        minecraft = true;
        ps2 = true;
        switch = true;
        wii = true;
      };
      # kazuha deploys here and reaches it over ssh
      ssh.enable = true;
    };

    # big builds go to firefly with `just switch-remote`, once the deck's host
    # key is in keys/hosts/deck.pub and firefly has switched to it
    services.builder.use = "firefly";

    # the touchscreen and the controller get along best with niri
    i3.enable = false;
    river.enable = false;
  };

  jovian = {
    devices.steamdeck.enable = true;
    decky-loader.enable = true;

    steam = {
      enable = true;
      autoStart = true;
      inherit (config.dotnix) user;
      # "Switch to Desktop" in the power menu
      desktopSession = "niri";
    };
  };

  # jovian's pipewire source already has the libcamera 0.8 fix that nixpkgs
  # patches in, so the patch no longer applies. mkAfter puts this after
  # jovian's own overlay
  nixpkgs.overlays = lib.modules.mkAfter [
    (_: prev: {
      jovianPackages = prev.jovianPackages.overrideScope (
        _: jovian: {
          pipewire = jovian.pipewire.overrideAttrs (old: {
            patches = builtins.filter (
              patch: !lib.strings.hasSuffix "libcamera-0.8-compat.patch" (toString patch)
            ) old.patches;
          });
        }
      );
    })
  ];

  # the controller works the menu, so systemd-boot over the themed grub
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 10;
    };
    efi.canTouchEfiVariables = true;
  };

  # the release this machine was installed with, not the current one
  system.stateVersion = "27.05";
}
