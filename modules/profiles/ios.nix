# building iphone apps with xtool and installing them over usb. usbmuxd
# talks to the phone, xtool and the libimobiledevice tools talk to usbmuxd
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotnix.profiles.ios;
  inherit (config.dotnix) user;

  # 1.15.1, the newest release, doesn't compile on linux 7.4, evdi's main does.
  # it also has the patch nixpkgs adds. drop this once nixpkgs is past 1.15.1
  evdi = config.boot.kernelPackages.evdi.overrideAttrs {
    version = "1.15.1-unstable-2026-11-23";
    src = pkgs.fetchFromGitHub {
      owner = "DisplayLink";
      repo = "evdi";
      rev = "bd30781170116687cc6bc8615231dc8a9ab74205";
      hash = "sha256-f0RYmDbF5wdCEcfaNuv+7SdrDmbFluSTRSM9hIRo1Lk=";
    };
    patches = [ ];
  };
in

{
  options.dotnix.profiles.ios.enable = lib.options.mkEnableOption "xtool and usbmuxd for iphone apps";

  config = lib.modules.mkIf cfg.enable {
    services.usbmuxd.enable = true;
    users.users.${user}.extraGroups = [ "video" ];

    environment.systemPackages = with pkgs; [
      # keep-sorted start
      # ideviceinfo, idevicesyslog and friends
      libimobiledevice
      xtool
      # keep-sorted end
    ];

    boot = {
      extraModulePackages = [ evdi ];
      kernelModules = [ "evdi" ];
      extraModprobeConfig = "options evdi initial_device_count=1";
    };
  };
}
