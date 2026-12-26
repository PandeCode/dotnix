# dotnix.sandbox.<unit>: services that run other people's code, like
# extensions. they get the internet, their own state and one folder of yours,
# but not the rest of the shared files, the home network or the other services
# here, which trust whatever comes from this machine
{ config, lib, ... }:

let
  inherit (lib.options) mkOption;
  inherit (lib) types;

  cfg = config.dotnix.sandbox;
  units = lib.attrsets.attrValues cfg;
  users = lib.lists.unique (map (unit: unit.user) units);
  folders = lib.lists.unique (lib.lists.filter (f: f != null) (map (unit: unit.folder) units));

  # dns, and what the user's own units need
  ports =
    user:
    lib.lists.unique (
      [ 53 ] ++ lib.lists.concatMap (unit: lib.lists.optionals (unit.user == user) unit.ports) units
    );
in

{
  options.dotnix.sandbox = mkOption {
    default = { };
    description = "Units that run other people's code, by name.";
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
        {
          options = {
            user = mkOption {
              type = types.str;
              default = name;
              description = "Who it runs as, made here.";
            };

            folder = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "A folder it fills together with you, through the users group.";
            };

            ports = mkOption {
              type = types.listOf types.port;
              default = [ ];
              description = "Ports on this machine that its user may connect to.";
            };
          };
        }
      )
    );
  };

  config = lib.modules.mkIf (cfg != { }) {
    users.users = lib.attrsets.genAttrs users (user: {
      isSystemUser = true;
      group = user;
    });
    users.groups = lib.attrsets.genAttrs users (_: { });

    systemd.tmpfiles.rules = map (folder: "d ${folder} 2770 ${config.dotnix.user} users -") folders;

    systemd.services = lib.attrsets.mapAttrs (
      _: unit:
      let
        folder = lib.lists.optional (unit.folder != null) unit.folder;
      in
      {
        unitConfig.RequiresMountsFor = folder;
        serviceConfig = {
          User = unit.user;
          SupplementaryGroups = lib.lists.optional (folder != [ ]) "users";
          TemporaryFileSystem = "/srv:ro";
          BindPaths = folder;
          # its builds can fetch, as another user
          InaccessiblePaths = "-/nix/var/nix/daemon-socket";

          CapabilityBoundingSet = "";
          LockPersonality = true;
          NoNewPrivileges = true;
          PrivateDevices = true;
          PrivateTmp = true;
          ProtectClock = true;
          ProtectControlGroups = true;
          ProtectHome = true;
          ProtectHostname = true;
          ProtectKernelLogs = true;
          ProtectKernelModules = true;
          ProtectKernelTunables = true;
          ProtectSystem = "strict";
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
            "AF_UNIX"
          ];
          RestrictNamespaces = true;
          RestrictRealtime = true;
          RestrictSUIDSGID = true;
        };
      }
    ) cfg;

    # replies are let through. this machine's tailscale address is on lo too,
    # where caddy would take them for you
    networking.firewall = {
      extraCommands = ''
        ip46tables -N sandbox 2>/dev/null || ip46tables -F sandbox
        ip46tables -I OUTPUT -m conntrack --ctstate NEW -j sandbox
      ''
      + lib.strings.concatMapStrings (user: ''
        for protocol in tcp udp; do
          ip46tables -A sandbox -m owner --uid-owner ${user} -p $protocol -m multiport --dports ${
            lib.strings.concatMapStringsSep "," toString (ports user)
          } -j RETURN
        done
        ip46tables -A sandbox -m owner --uid-owner ${user} -o lo -j REJECT
        iptables -w -A sandbox -m owner --uid-owner ${user} -d 10.0.0.0/8,100.64.0.0/10,169.254.0.0/16,172.16.0.0/12,192.168.0.0/16 -j REJECT
        ip6tables -w -A sandbox -m owner --uid-owner ${user} -d fc00::/7,fe80::/10 -j REJECT
      '') users;
      extraStopCommands = ''
        ip46tables -D OUTPUT -m conntrack --ctstate NEW -j sandbox 2>/dev/null || true
        ip46tables -F sandbox 2>/dev/null || true
        ip46tables -X sandbox 2>/dev/null || true
      '';
    };
  };
}
