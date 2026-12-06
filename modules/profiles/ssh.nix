# every keys/*.pub may log in as dotnix.user, and nothing else can. keys in
# keys/revoked never can, wherever they turn up
{
  config,
  lib,
  self,
  ...
}:

let
  inherit (lib.attrsets) attrNames filterAttrs;
  inherit (lib.strings) hasSuffix;

  dir = "${self}/keys";

  names =
    if builtins.pathExists dir then
      attrNames (
        filterAttrs (name: type: type == "regular" && hasSuffix ".pub" name) (builtins.readDir dir)
      )
    else
      [ ];
  keys = map (name: "${dir}/${name}") names;
in

{
  options.dotnix.profiles.ssh.enable = lib.options.mkEnableOption "logging in over ssh, with a key";

  config = lib.modules.mkIf config.dotnix.profiles.ssh.enable {
    services.openssh = {
      enable = true;
      settings = {
        AllowUsers = [ config.dotnix.user ];
        KbdInteractiveAuthentication = false;
        PasswordAuthentication = false;
        PermitRootLogin = "no";
        RevokedKeys = "${../../keys/revoked}";
      };
    };

    users.users.${config.dotnix.user}.openssh.authorizedKeys.keyFiles = keys;

    dotnix.services.dashboard.copy = lib.attrsets.listToAttrs (
      map (name: {
        name = "SSH key ${lib.strings.removeSuffix ".pub" name}";
        value = {
          group = "Keys";
          file = "${dir}/${name}";
          description = "May log in to ${config.networking.hostName} as ${config.dotnix.user}";
        };
      }) names
    );

    assertions = [
      {
        assertion = keys != [ ];
        message = "dotnix.profiles.ssh: no keys/*.pub, so nobody could log in.";
      }
    ];
  };
}
