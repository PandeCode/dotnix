# every machine keeps a clone of dotnix-private, cloned at boot or on a switch
# once github knows this machine's ssh key. an existing clone is left alone
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.dotnix) user privatePath;
  inherit (config.users.users.${user}) home;
in

{
  # github's published key, since nobody is there to accept it
  programs.ssh.knownHosts."github.com".publicKey =
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";

  systemd.services.dotnix-private = {
    description = "Clone dotnix-private";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [
      pkgs.git
      pkgs.openssh
    ];
    environment.GIT_SSH_COMMAND = "ssh -o BatchMode=yes";
    script = "git clone git@github.com:PandeCode/dotnix-private.git ${lib.strings.escapeShellArg privatePath}";
    unitConfig = {
      ConditionPathExists = "!${privatePath}";
      # the live system and a new machine have no key yet
      ConditionPathExistsGlob = "${home}/.ssh/id_*.pub";
    };
    serviceConfig = {
      Type = "oneshot";
      User = user;
    };
  };
}
