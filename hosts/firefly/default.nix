# ASUS TUF, Intel with an RTX 2050; a server now, lid shut
{ config, inputs, ... }:

{
  imports = [
    ./hardware.nix
    ./services.nix
    inputs.nixos-hardware.nixosModules.common-cpu-intel
    inputs.nixos-hardware.nixosModules.common-pc-laptop
    inputs.nixos-hardware.nixosModules.common-pc-ssd
  ];

  dotnix = {
    user = "shawn";

    profiles = {
      base.enable = true;
      boot.enable = true;
      # the gpu and the second drive, for projects that need them
      compute.enable = true;
      desktop = {
        enable = true;
        minimal = true;
      };
      # for the charge limit; the server profile keeps it awake
      laptop.enable = true;
      server.enable = true;
    };

    # the GPU sleeps until something computes on it
    hardware.nvidia = {
      enable = true;
      prime = {
        enable = true;
        intelBusId = "PCI:0:2:0";
        nvidiaBusId = "PCI:1:0:0";
      };
    };
  };

  # opens its secrets with its own ssh host key
  dotnix.secrets.hostKey = true;
  # a failing drive shows up in ntfy before it takes the files with it
  dotnix.notify.disks = true;
  # merged update prs switch in overnight, and the other machines' systems
  # are built here too, so they come from the cache instead of building there
  dotnix.upgrade = {
    enable = true;
    prebuild = [
      "deck"
      "kazuha"
    ];
  };

  # `rofi-exit-node.sh firefly` on another machine puts it on a vpn for a
  # while: no sudo, replies through the node get past the firewall, and the
  # timer that ends it outlives the ssh login. a reboot loses that timer, so
  # every start clears the exit node
  services.tailscale = {
    useRoutingFeatures = "client";
    extraSetFlags = [
      "--operator=${config.dotnix.user}"
      "--exit-node="
    ];
  };
  users.users.${config.dotnix.user}.linger = true;

  # the second drive: music, backups, anything big. nofail, so a dead drive
  # costs the services on it, not the boot
  fileSystems."/srv" = {
    device = "/dev/disk/by-label/data";
    fsType = "ext4";
    options = [ "nofail" ];
  };

  # the release this machine was installed with, not the current one
  system.stateVersion = "25.05";
}
