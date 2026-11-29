# dav.<domain>: radicale, calendars and contacts over caldav and carddav,
# for the phone and any calendar app
{ config, lib, ... }:

let
  inherit (lib.options) mkEnableOption;
  inherit (config.dotnix) user;

  cfg = config.dotnix.services.dav;

  port = 5232;
  state = "/var/lib/radicale";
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
      };
      services.files.views.calendars = "${state}/collections/collection-root/${user}";
      backup.paths = [ state ];
    };
  };
}
