# <name>.home.arpa for every site, over tailscale only, with certificates
# from caddy's own CA. tailscale already knows whose device sent each
# request, so that is the login: caddy asks tailscaled and lets your devices
# in, with no password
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

  cfg = config.dotnix.home;

  ca = "${self}/keys/home-ca.crt";

  signsIn = site: site.protect || site.user != null;
  tailscale = lib.lists.any signsIn (lib.attrsets.attrValues cfg.sites);
  auth = config.services.tailscaleAuth;

  # tailscale.nginx-auth answers 204 with the user's login for anyone on an
  # untagged device of the tailnet, 401 or 403 for the rest:
  # https://github.com/tailscale/tailscale/blob/main/cmd/nginx-auth/nginx-auth.go
  # without protect a failed check doesn't stop the request, it only goes on
  # without a user, so the app's own login, tokens and api clients still work.
  # forward_auth drops a Tailscale-User the client sent itself on the way
  signIn =
    site:
    # caddy
    ''
      forward_auth unix/${auth.socketPath} {
        uri /
        header_up Remote-Addr {remote_host}
        header_up Remote-Port {remote_port}
        copy_headers Tailscale-User
    ''
    + lib.strings.optionalString (!site.protect) ''
      handle_response {
        request_header -Tailscale-User
      }
    ''
    + ''
      }
    ''
    + lib.strings.optionalString (site.user != null) ''
      @tailscale header Tailscale-User *
      @stranger not header Tailscale-User *
      request_header @stranger -Remote-User
      request_header @tailscale Remote-User ${site.user}
    '';

  # site names by the port they proxy to
  byPort = lib.lists.groupBy' (names: name: names ++ [ name ]) [ ] (
    name: toString cfg.sites.${name}.port
  ) (lib.lists.filter (name: cfg.sites.${name}.port != null) (lib.attrsets.attrNames cfg.sites));

  # browsers say where a call comes from, apps send neither header
  refuseOthers = name: ''
    @elsewhere `path('/api', '/api/*') && (header({'Sec-Fetch-Site': ['cross-site', 'same-site']}) || (header({'Origin': '*'}) && !header({'Origin': 'https://${name}.${cfg.domain}'})))`
    respond @elsewhere 403
  '';
in

{
  options.dotnix.home = {
    enable = mkEnableOption "serving dotnix.home.sites to the tailnet";

    domain = mkOption {
      type = types.str;
      default = "home.arpa";
    };

    address = mkOption {
      type = types.str;
      example = "100.64.0.1";
      description = "This machine's tailscale address, from `tailscale ip -4`. Every name points here.";
    };

    sites = mkOption {
      type = types.attrsOf (
        types.submodule {
          options = {
            port = mkOption {
              type = types.nullOr types.port;
              default = null;
              description = "A service on localhost to pass requests to.";
            };

            socket = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "A unix socket to pass requests to, for services only caddy should reach.";
            };

            upstream = mkOption {
              type = types.nullOr types.str;
              default = null;
              example = "10.233.1.2:80";
              description = "An address and port off localhost to pass requests to, such as a container's.";
            };

            root = mkOption {
              type = types.nullOr types.path;
              default = null;
              description = "A folder of files to serve instead.";
            };

            extraConfig = mkOption {
              type = types.lines;
              default = "";
              description = "More caddy directives for the site.";
            };

            listed = mkOption {
              type = types.bool;
              default = true;
              description = "Shown on the start page.";
            };

            checked = mkOption {
              type = types.bool;
              default = true;
              description = "Checked on the status page, with an alert when it is down.";
            };

            protect = mkEnableOption "letting in only your own devices, for apps with no login of their own";

            ownPages = mkEnableOption "answering /api only to its own page and to apps, for servers that let any website in your browser call them";

            user = mkOption {
              type = types.nullOr types.str;
              default = null;
              example = "shawn";
              description = ''
                Who the app is told is signed in, in a Remote-User header,
                when the request comes from one of your devices. For apps
                that trust their proxy for that; anything else reaches the
                app with no Remote-User and gets its own login.
              '';
            };
          };
        }
      );
      default = { };
      description = "Each <name> is served at https://<name>.<domain>, from a port on localhost, a socket, another address or a folder.";
    };

    adblock = {
      enable =
        mkEnableOption "blocking ads and trackers for every machine that asks this server for DNS"
        // {
          default = true;
        };

      lists = mkOption {
        type = types.listOf types.str;
        default = [ "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/wildcard/pro.txt" ];
        description = "Blocklists to download, refreshed daily.";
      };

      allow = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "*.example.com" ];
        description = "Domains to let through even when a list blocks them.";
      };
    };

    passwordFile = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Your password for what tailscale can't sign you in to, like vnc, read at run time, so a secret's path.";
    };

    ca = mkOption {
      type = types.nullOr types.path;
      default = if builtins.pathExists ca then ca else null;
      defaultText = lib.literalExpression ''"''${self}/keys/home-ca.crt" when it exists'';
      description = "The root certificate of the server's CA, trusted by every machine.";
    };
  };

  config = mkMerge [
    (mkIf (cfg.ca != null) {
      security.pki.certificateFiles = [ cfg.ca ];
      dotnix.services.dashboard.copy."Home CA" = {
        group = "Keys";
        file = cfg.ca;
        description = "Trust it on a new device to open *.${cfg.domain} without warnings";
      };
    })

    (mkIf cfg.enable {
      assertions =
        lib.attrsets.mapAttrsToList (name: site: {
          assertion =
            lib.lists.count (x: x != null) [
              site.port
              site.socket
              site.upstream
              site.root
            ] == 1;
          message = "dotnix.home.sites.${name} needs exactly one of port, socket, upstream and root.";
        }) cfg.sites
        ++ lib.attrsets.mapAttrsToList (port: names: {
          assertion = lib.lists.length names == 1;
          message = "dotnix.home.sites ${lib.strings.concatStringsSep " and " names} share port ${port}.";
        }) byPort;

      services.blocky = {
        enable = true;
        settings = {
          ports.dns = 53;
          upstreams.groups.default = [
            "1.1.1.1"
            "9.9.9.9"
          ];
          # list downloads and upstreams resolve without going through blocky itself
          bootstrapDns = [ "1.1.1.1" ];
          # subdomains included
          customDNS.mapping.${cfg.domain} = cfg.address;
          # for the blocky cli: `blocky blocking disable --duration 5m`
          ports.http = "127.0.0.1:4000";
          caching.prefetching = true;
          blocking = mkIf cfg.adblock.enable {
            denylists.ads = cfg.adblock.lists;
            allowlists.ads = mkIf (cfg.adblock.allow != [ ]) [ (lib.strings.concatLines cfg.adblock.allow) ];
            clientGroupsBlock.default = [ "ads" ];
            # answer straight away and block once the lists are in, so names never stop resolving
            loading.strategy = "fast";
          };
        };
      };

      environment.systemPackages = [ config.services.blocky.package ];

      services.caddy = {
        enable = true;
        # the store is read-only; machines trust the CA through dotnix.home.ca.
        # no admin api, since anything on this machine could load a config
        # through it and read the CA's key, so a new config restarts caddy
        globalConfig = ''
          skip_install_trust
          admin off
        '';
        enableReload = false;
        virtualHosts = lib.attrsets.mapAttrs' (
          name: site:
          lib.attrsets.nameValuePair "${name}.${cfg.domain}" {
            extraConfig = ''
              tls internal
              ${lib.strings.optionalString (signsIn site) (signIn site)}
              ${lib.strings.optionalString site.ownPages (refuseOthers name)}
              ${site.extraConfig}
            ''
            + (
              if site.port != null then
                "reverse_proxy 127.0.0.1:${toString site.port}"
              else if site.socket != null then
                "reverse_proxy unix/${site.socket}"
              else if site.upstream != null then
                "reverse_proxy ${site.upstream}"
              else
                ''
                  root * ${site.root}
                  file_server
                ''
            );
          }
        ) cfg.sites;
      };

      services.tailscaleAuth.enable = tailscale;
      users.users.${config.services.caddy.user}.extraGroups = mkIf tailscale [ auth.group ];

      # caddy's CA: losing its key means trusting a new one everywhere
      dotnix.backup.paths = [ "/var/lib/caddy" ];

      networking.firewall.interfaces.${config.services.tailscale.interfaceName} = {
        allowedTCPPorts = [
          53
          443
        ];
        allowedUDPPorts = [ 53 ];
      };
    })
  ];
}
