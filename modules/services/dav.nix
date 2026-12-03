# dav.<domain>: radicale, calendars and contacts over caldav and carddav,
# for the phone and any calendar app. dav.<domain>/setup.mobileconfig adds
# both to an iphone, ipad or mac in one install
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib.options) mkEnableOption;
  inherit (config.dotnix) user;

  cfg = config.dotnix.services.dav;

  port = 5232;
  state = "/var/lib/radicale";

  host = "dav.${config.dotnix.home.domain}";
  profileFile = "setup.mobileconfig";

  # the same uuid on every build, so installing it again replaces the old one
  uuid =
    name:
    let
      hash = builtins.hashString "sha256" "${host}/${name}";
      part = start: length: lib.strings.substring start length hash;
    in
    "${part 0 8}-${part 8 4}-${part 12 4}-${part 16 4}-${part 20 12}";

  identifier = lib.strings.concatStringsSep "." (
    lib.lists.reverseList (lib.strings.splitString "." host)
  );

  # no password in it: caddy has already signed you in, so ios asks for one
  # while installing and any word does
  account = kind: what: {
    PayloadType = "com.apple.${lib.strings.toLower kind}.account";
    PayloadVersion = 1;
    PayloadIdentifier = "${identifier}.${lib.strings.toLower kind}";
    PayloadUUID = uuid kind;
    PayloadDisplayName = "${host} ${what}";
    "${kind}AccountDescription" = host;
    "${kind}HostName" = host;
    "${kind}Port" = 443;
    "${kind}UseSSL" = true;
    "${kind}Username" = user;
    "${kind}PrincipalURL" = "https://${host}/${user}/";
  };

  profile = pkgs.writeTextDir profileFile (
    lib.generators.toPlist { escape = true; } {
      PayloadType = "Configuration";
      PayloadVersion = 1;
      PayloadIdentifier = identifier;
      PayloadUUID = uuid "profile";
      PayloadDisplayName = host;
      PayloadContent = [
        (account "CalDAV" "calendars")
        (account "CardDAV" "contacts")
      ];
    }
  );
in

{
  options.dotnix.services.dav.enable = mkEnableOption "radicale, at dav.<domain>";

  config = lib.modules.mkIf cfg.enable {
    services.radicale = {
      enable = true;
      settings = {
        server.hosts = [ "127.0.0.1:${toString port}" ];
        # caddy names you in Remote-User. radicale takes whatever it says,
        # and any password without it, so caddy lets in only your devices
        auth.type = "http_remote_user";
        storage.filesystem_folder = "${state}/collections";
        # each user sees only their own calendars and contacts
        rights.type = "owner_only";
      };
    };

    dotnix = {
      home.sites.dav = {
        inherit port user;
        protect = true;
        # the type tells safari to offer it as a profile to install
        extraConfig = ''
          handle /${profileFile} {
            root * ${profile}
            header Content-Type application/x-apple-aspen-config
            file_server
          }
        '';
      };
      services.dashboard.links."Calendars and contacts" = {
        url = "https://${host}/${profileFile}";
        description = "iPhone, iPad or Mac: adds them to Calendar and Contacts";
      };
      services.files.views.calendars = "${state}/collections/collection-root/${user}";
      backup.paths = [ state ];
    };
  };
}
