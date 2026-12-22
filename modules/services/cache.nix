# cache.<domain>: this machine's nix store as a signed binary cache, so the
# other machines download what it has built instead of building it again.
# with `upload`, github actions copies the hosts it builds into it too
{
  config,
  lib,
  self,
  ...
}:

let
  inherit (lib.modules) mkIf mkMerge;
  inherit (lib.options) mkEnableOption mkOption;
  inherit (lib) types;

  cfg = config.dotnix.services.cache;

  port = 5000;

  # the public half of the signing key, made with
  # `nix-store --generate-binary-cache-key cache.<domain>-1 secret public`
  key = "${self}/keys/nix-cache";
  publicKey = lib.strings.trim (builtins.readFile key);

  # the build workflow logs in with keys/ci/ssh.pub and signs what it copies
  # with the secret half of keys/ci/nix. kept out of keys/*.pub, which may
  # log in as dotnix.user
  ci = "nixci";
  ciSsh = "${self}/keys/ci/ssh.pub";
  ciKey = "${self}/keys/ci/nix";
  ciKeys = builtins.pathExists ciSsh && builtins.pathExists ciKey;
in

{
  options.dotnix.services.cache = {
    enable = mkEnableOption "a binary cache of this machine's store, at cache.<domain>";

    signKeyPath = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "The secret half of the key in keys/nix-cache, read at run time, so a secret's path. Unsigned paths are refused by the other machines.";
    };

    upload = mkEnableOption ''
      the build workflow copying hosts into this store over the tailnet, as
      ${ci}. It is not a trusted nix user, so only paths signed with
      keys/ci/nix get in, and its key can do nothing but talk to the nix daemon
    '';
  };

  config = mkMerge [
    (mkIf cfg.enable {
      services.harmonia.cache = {
        enable = true;
        signKeyPaths = lib.lists.optional (cfg.signKeyPath != null) cfg.signKeyPath;
        settings.bind = "127.0.0.1:${toString port}";
      };

      dotnix = {
        home.sites.cache = { inherit port; };
        services.dashboard.copy = mkIf (builtins.pathExists key) {
          "Cache key" = {
            group = "Keys";
            file = key;
            description = "Public key the cache signs with";
          };
          "Cache in nix.conf" = {
            group = "Snippets";
            text = ''
              extra-substituters = https://cache.${config.dotnix.home.domain}
              extra-trusted-public-keys = ${publicKey}
              connect-timeout = 5'';
            description = "For /etc/nix/nix.conf on a machine without dotnix";
          };
        };
      };
    })

    (mkIf (cfg.enable && cfg.upload && ciKeys) {
      users = {
        users.${ci} = {
          isSystemUser = true;
          group = ci;
          # nix-daemon --stdio runs in it
          useDefaultShell = true;
          openssh.authorizedKeys.keys = [
            ''restrict,command="${config.nix.package}/bin/nix-daemon --stdio" ${lib.strings.fileContents ciSsh}''
          ];
        };
        groups.${ci} = { };
      };

      services.openssh.settings.AllowUsers = [ ci ];
      nix.settings.extra-trusted-public-keys = [ (lib.strings.trim (builtins.readFile ciKey)) ];
    })

    {
      assertions = [
        {
          assertion = cfg.upload -> cfg.enable && ciKeys;
          message = "dotnix.services.cache.upload: needs cache.enable, keys/ci/ssh.pub and keys/ci/nix.";
        }
      ];
    }

    # every other machine that trusts the home CA uses it
    (mkIf (!cfg.enable && config.dotnix.home.ca != null && builtins.pathExists key) {
      dotnix.nix.caches = [
        {
          url = "https://cache.${config.dotnix.home.domain}";
          key = publicKey;
        }
      ];

      # off the tailnet it can't be reached; give up on it quickly
      nix.settings.connect-timeout = 5;
    })
  ];
}
