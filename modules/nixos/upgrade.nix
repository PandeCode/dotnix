# dotnix.upgrade: every night this machine builds its private flake with
# the newest dotnix and switches to it, so merged update prs land on their
# own. the clone and its lock file are left as they are
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.dotnix) user;
  inherit (config.users.users.${user}) home;

  inherit (config.dotnix.notify) url;

  cfg = config.dotnix.upgrade;
in

{
  options.dotnix.upgrade = {
    enable = lib.options.mkEnableOption "switching to the newest dotnix every night";

    flake = lib.options.mkOption {
      type = lib.types.str;
      default = "${home}/dotnix-private";
      defaultText = lib.literalExpression ''"<home of dotnix.user>/dotnix-private"'';
      description = "The clone of the private flake this machine is built from.";
    };

    dotnix = lib.options.mkOption {
      type = lib.types.str;
      default = "github:PandeCode/dotnix";
      description = "Where the newest dotnix comes from.";
    };

    prebuild = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "deck" ];
      description = "Other machines to build here after the switch and keep in the store, so a binary cache on this machine has them before they ask. Each comes from the private flake when it has the host, else from the newest dotnix.";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    dotnix.notify.units = [ "dotnix-upgrade" ];

    systemd.services.dotnix-upgrade = {
      description = "Switch to the newest dotnix";
      path = [
        config.nix.package
        pkgs.curl
        pkgs.git
        pkgs.util-linux
      ];
      # built as you, since nix won't open a git repo someone else owns.
      # only committed work is built, and dotnix brings its own lock, since
      # an override alone keeps the private lock's old pins under it
      script = ''
        as() { runuser -u ${user} -- env HOME=${home} "$@"; }
        flake="git+file://${cfg.flake}?ref=HEAD"
        lock=$(as mktemp -d)/flake.lock
        trap 'rm -rf "$(dirname "$lock")"' EXIT

        as nix flake update dotnix --flake "$flake" \
          --override-input dotnix ${cfg.dotnix} --output-lock-file "$lock"
        system=$(as nix build --no-link --print-out-paths \
          --reference-lock-file "$lock" --no-write-lock-file \
          "$flake#nixosConfigurations.${config.networking.hostName}.config.system.build.toplevel")

        # a switch that failed halfway is tried again the next night
        if [ "$system" != "$(cat "$STATE_DIRECTORY/system" 2>/dev/null)" ]; then
          nix-env --profile /nix/var/nix/profiles/system --set "$system"
          "$system/bin/switch-to-configuration" switch
          echo "$system" >"$STATE_DIRECTORY/system"
        fi
        ${lib.strings.optionalString (url != null) ''

          # a new kernel only runs after a reboot
          if [ "$(readlink -f /run/booted-system/kernel)" != "$(readlink -f "$system/kernel")" ]; then
            curl --fail --silent --show-error --retry 5 --retry-all-errors --retry-delay 15 \
              --header "Title: ${config.networking.hostName} needs a reboot" \
              --data-binary "for its new kernel" ${lib.strings.escapeShellArg url}
          fi
        ''}
        ${lib.strings.concatMapStrings (host: ''

          # from the private flake when it has the host, so it matches what
          # that machine switches to; kept as a gc root until the next night
          if as nix eval --reference-lock-file "$lock" --no-write-lock-file \
            "$flake#nixosConfigurations" --apply 'hosts: hosts ? ${host}' | grep -q true; then
            built=$(as nix build --no-link --print-out-paths \
              --reference-lock-file "$lock" --no-write-lock-file \
              "$flake#nixosConfigurations.${host}.config.system.build.toplevel")
          else
            built=$(nix build --no-link --print-out-paths \
              "${cfg.dotnix}#nixosConfigurations.${host}.config.system.build.toplevel")
          fi
          nix-store --add-root "$STATE_DIRECTORY/prebuild-${host}" --realise "$built" >/dev/null
        '') cfg.prebuild}
      '';
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        StateDirectory = "dotnix-upgrade";
        TimeoutStartSec = "3h";
      };
      # the switch it runs must not stop it halfway
      restartIfChanged = false;
      unitConfig.X-StopOnRemoval = false;
    };

    # after the backup and the store cleanup; a missed night runs at boot
    systemd.timers.dotnix-upgrade = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "04:30";
        Persistent = true;
      };
    };
  };
}
