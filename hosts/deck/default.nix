# Steam Deck OLED: steam's gaming mode at boot, niri for desktop mode
{ config, inputs, ... }:

{
  imports = [
    ./disko.nix
    ./hardware.nix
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
        ps2 = true;
        switch = true;
        wii = true;
      };
      # kazuha deploys here and reaches it over ssh
      ssh.enable = true;
    };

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
