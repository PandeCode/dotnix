# home.<domain>: the weather, this machine's load, links that open the
# services in their apps, addresses, keys and commands to copy or download,
# an up/down light for every site, news and new releases of what it runs.
# status.<domain>: gatus checking each site end to end, name, certificate and
# all, and telling ntfy when one goes down
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.dotnix) home;
  inherit (home) theme;

  cfg = config.dotnix.services.dashboard;

  glancePort = 8081;
  gatusPort = 8082;

  url = name: "https://${name}.${home.domain}";

  ntfy = config.dotnix.services.ntfy.enable;

  # the copy boxes are made at start, since some addresses end in a key that
  # only exists at run time
  copyBox = "/run/dashboard-copy/box.html";
  keyFiles = lib.lists.unique (
    lib.lists.filter (f: f != null) (lib.attrsets.mapAttrsToList (_: item: item.keyFile) cfg.copy)
  );
  groups = lib.lists.groupBy (title: cfg.copy.${title}.group) (lib.attrsets.attrNames cfg.copy);

  # served by glance at /assets/<name>
  files = lib.attrsets.filterAttrs (_: item: item.file != null) cfg.copy;
  fileName = item: builtins.unsafeDiscardStringContext (baseNameOf item.file);
  assets = pkgs.linkFarm "dashboard-files" (
    lib.attrsets.mapAttrsToList (_: item: {
      name = fileName item;
      path = item.file;
    }) files
  );

  copyItem =
    title:
    let
      item = cfg.copy.${title};
    in
    ''
      # html
      printf '%s' '<li><div class="size-h4 color-highlight">${lib.strings.escapeXML title}</div><div class="flex items-center gap-10"><code class="flex-1 min-width-0 break-all" style="white-space: pre-wrap; max-height: 8em; overflow: auto; user-select: all; -webkit-user-select: all">${lib.strings.escapeXML item.text}'
      ${lib.strings.optionalString (
        item.keyFile != null
      ) "key ${lib.strings.escapeShellArg item.keyFile}"}
      # html
      printf '%s' '</code><button class="color-primary" style="background: none; border: 0; cursor: pointer" onclick="navigator.clipboard.writeText(this.previousElementSibling.textContent); this.textContent = &quot;copied&quot;">copy</button>${
        lib.strings.optionalString (item.file != null)
          "<a class=\"color-primary\" href=\"/assets/${lib.strings.escapeXML (fileName item)}\" download>download</a>"
      }</div>${
        lib.strings.optionalString (
          item.description != ""
        ) "<div>${lib.strings.escapeXML item.description}</div>"
      }</li>'
    '';

  copyGroup = group: titles: ''
    # html
    printf '%s' '<div class="widget"><div class="widget-header"><h2 class="uppercase">${lib.strings.escapeXML group}</h2></div><div class="widget-content"><ul class="list list-gap-14">'
    ${lib.strings.concatMapStrings copyItem titles}
    printf '%s' '</ul></div></div>'
  '';

  makeCopyBox = pkgs.writeShellApplication {
    name = "dashboard-copy";
    runtimeInputs = [ pkgs.gnused ];
    text =
      # bash
      ''
        key() {
          if [ -s "$1" ]; then
            sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g' "$1" | tr -d '\n'
          else
            printf '&lt;made on its first start&gt;'
          fi
        }

        {
          ${lib.strings.concatStrings (lib.attrsets.mapAttrsToList copyGroup groups)}
        } >${copyBox}
      '';
  };

  # the page's address comes from its name
  refresh = pkgs.writeShellApplication {
    name = "dashboard-refresh";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
    ];
    text = ''
      # it may still be starting
      while sleep 5; do
        curl -s -o /dev/null http://127.0.0.1:${toString glancePort}/api/pages/${lib.strings.toLower config.networking.hostName}/content/ || true
      done
    '';
  };

  # where each service announces its releases
  repos = {
    atuin = "atuinsh/atuin";
    beszel = "henrygd/beszel";
    books = "Kareadita/Kavita";
    dav = "Kozea/Radicale";
    files = "gtsteffaniak/filebrowser";
    firefox = "mozilla-services/syncstorage-rs";
    forgejo = "codeberg:forgejo/forgejo";
    manga = "Suwayomi/Suwayomi-Server";
    money = "simonmichael/hledger";
    navidrome = "navidrome/navidrome";
    news = "miniflux/v2";
    novels = "lncrawl/lightnovel-crawler";
    ntfy = "binwiederhier/ntfy";
    office = "ONLYOFFICE/DocumentServer";
    papers = "paperless-ngx/paperless-ngx";
    pdf = "alam00000/bentopdf";
    photos = "immich-app/immich";
    read = "codeberg:readeck/readeck";
    syncthing = "syncthing/syncthing";
    term = "tsl0922/ttyd";
  };
in

{
  options.dotnix.services.dashboard = {
    enable = lib.options.mkEnableOption "a start page and status checks for dotnix.home.sites";

    weather = lib.options.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "Worcester, United States";
      description = "Place to show the weather for, or null for none.";
    };

    feeds = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "RSS and Atom feeds to show.";
    };

    links = lib.options.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            url = lib.options.mkOption { type = lib.types.str; };
            description = lib.options.mkOption {
              type = lib.types.str;
              default = "";
            };
          };
        }
      );
      default = { };
      description = "Links by title that open an app rather than a page, such as an smb share. Services add their own.";
    };

    copy = lib.options.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { config, ... }:
          {
            options = {
              group = lib.options.mkOption {
                type = lib.types.str;
                default = "Copy into an app";
                example = "Commands";
                description = "The box it goes in, one box per group.";
              };
              file = lib.options.mkOption {
                type = lib.types.nullOr lib.types.path;
                default = null;
                description = "A public file, such as a key, to download from /assets/<its name>. text defaults to what it holds.";
              };
              text = lib.options.mkOption {
                type = lib.types.str;
                defaultText = lib.literalMD "what file holds, when it is set";
                description = "What to copy, or its start when keyFile holds the rest.";
              };
              keyFile = lib.options.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "A file read at run time that goes on the end of text, for an address with a key in it.";
              };
              description = lib.options.mkOption {
                type = lib.types.str;
                default = "";
              };
            };
            config.text = lib.modules.mkIf (config.file != null) (
              lib.modules.mkDefault (lib.strings.trim (builtins.readFile config.file))
            );
          }
        )
      );
      default = { };
      description = "Text by title to copy, such as a catalog address, a public key or a command. Services add their own.";
    };

    releases = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "glanceapp/glance"
        "TwiN/gatus"
        "0xERR0R/blocky"
      ]
      ++ lib.attrsets.attrValues (
        lib.attrsets.filterAttrs (name: _: config.dotnix.services.${name}.enable) repos
      );
      defaultText = lib.literalMD "the start page, gatus, blocky and every enabled service";
      description = "Repositories to show new releases of, in glance's notation.";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = lib.attrsets.mapAttrsToList (name: titles: {
      assertion = lib.lists.length titles == 1;
      message = "dotnix.services.dashboard.copy ${lib.strings.concatStringsSep " and " titles} share the file name ${name}.";
    }) (lib.lists.groupBy (title: fileName files.${title}) (lib.attrsets.attrNames files));

    services.glance = {
      enable = true;
      settings = {
        server = {
          port = glancePort;
          assets-path = lib.modules.mkIf (files != { }) assets;
        };
        # stylix sets the colors; the accent and the font come from here
        theme.primary-color = lib.modules.mkIf (theme != null) (
          lib.modules.mkForce (lib.strings.replaceStrings [ "%" ] [ "" ] theme.hsl.accent)
        );
        document.head = lib.modules.mkIf (theme != null) ''
          <style>
            ${theme.import}
            html, body, input, button { font-family: var(--font); }
          </style>
        '';
        pages = [
          {
            name = config.networking.hostName;
            columns = [
              {
                size = "small";
                widgets =
                  lib.lists.optional (cfg.weather != null) {
                    type = "weather";
                    location = cfg.weather;
                  }
                  ++ [
                    {
                      type = "server-stats";
                      servers = [
                        {
                          type = "local";
                          name = config.networking.hostName;
                        }
                      ];
                    }
                  ]
                  ++ lib.lists.optional (cfg.links != { }) {
                    type = "bookmarks";
                    title = "Open in an app";
                    # the app opens, so a new tab would only be left empty
                    groups = [
                      {
                        same-tab = true;
                        links = lib.attrsets.mapAttrsToList (title: link: {
                          inherit title;
                          inherit (link) url description;
                        }) cfg.links;
                      }
                    ];
                  };
              }
              {
                size = "full";
                widgets =
                  lib.lists.optional config.dotnix.services.search.enable {
                    type = "search";
                    search-engine = "${url "search"}/search?q={QUERY}";
                    autofocus = true;
                  }
                  ++ [
                    {
                      type = "monitor";
                      title = "Sites";
                      # status.<domain> looks every minute and tells ntfy
                      cache = "5m";
                      sites = lib.attrsets.mapAttrsToList (
                        name: site:
                        {
                          title = name;
                          url = url name;
                        }
                        # straight to the service, so a broken proxy still shows
                        # which services are up
                        // lib.attrsets.optionalAttrs (site.port != null) {
                          check-url = "http://127.0.0.1:${toString site.port}";
                        }
                        # caddy turning this machine away means it is up
                        // lib.attrsets.optionalAttrs site.protect {
                          alt-status-codes = [
                            401
                            403
                          ];
                        }
                      ) (lib.attrsets.filterAttrs (_: site: site.listed) home.sites);
                    }
                  ]
                  ++ lib.lists.optional (cfg.copy != { }) {
                    type = "html";
                    source._secret = copyBox;
                  }
                  ++ lib.lists.optional (cfg.feeds != [ ]) {
                    type = "rss";
                    title = "News";
                    limit = 20;
                    collapse-after = 8;
                    feeds = map (url: { inherit url; }) cfg.feeds;
                  };
              }
              {
                size = "small";
                widgets = [
                  {
                    type = "releases";
                    # unauthenticated github allows 60 requests an hour
                    cache = "6h";
                    show-source-icon = true;
                    repositories = cfg.releases;
                  }
                ];
              }
            ];
          }
        ];
      };
    };

    services.gatus = {
      enable = true;
      settings = {
        ui = lib.attrsets.optionalAttrs (theme != null) {
          dark-mode = true;
          # its colors are "h s% l%" triplets
          custom-css = ''
            ${theme.import}
            /* above its own :root and :root.dark, in light mode too */
            html:root, html:root.dark {
            ${lib.strings.concatLines (
              lib.attrsets.mapAttrsToList (var: color: "  --${var}: ${theme.hsl.${color}};") {
                background = "base00";
                foreground = "base05";
                card = "base01";
                card-foreground = "base05";
                popover = "base01";
                popover-foreground = "base05";
                primary = "accent";
                primary-foreground = "base00";
                secondary = "base02";
                secondary-foreground = "base05";
                muted = "base02";
                muted-foreground = "base04";
                accent = "base02";
                accent-foreground = "base07";
                destructive = "error";
                destructive-foreground = "base00";
                border = "border";
                input = "border";
                ring = "accent";
              }
            )}
            }
            html, body, input, button { font-family: var(--font); }
          '';
        };
        web = {
          address = "127.0.0.1";
          port = gatusPort;
        };
        storage = {
          type = "sqlite";
          path = "/var/lib/gatus/data.db";
        };
        alerting = lib.attrsets.optionalAttrs ntfy {
          ntfy = {
            url = "http://${config.services.ntfy-sh.settings.listen-http}";
            topic = config.networking.hostName;
            default-alert.send-on-resolved = true;
          };
        };
        endpoints = lib.attrsets.mapAttrsToList (name: _: {
          inherit name;
          url = url name;
          interval = "1m";
          # blocky directly: this machine may not use itself for dns
          client.dns-resolver = "udp://127.0.0.1:53";
          conditions = [
            "[STATUS] < 500"
            # caddy's internal CA issues 12h certificates and renews them
            # with about 4h left, so less than 1h means renewal is broken
            "[CERTIFICATE_EXPIRATION] > 1h"
          ];
          alerts = lib.lists.optional ntfy { type = "ntfy"; };
        }) (lib.attrsets.filterAttrs (_: site: site.checked) home.sites);
      };
    };

    # glance only checks sites and feeds when someone opens the page, and shows
    # nothing until the slowest has answered. this opens it all the time, so
    # you find it ready
    systemd.services.dashboard-refresh = {
      description = "Keep the start page ready";
      wantedBy = [ "glance.service" ];
      after = [ "glance.service" ];
      partOf = [ "glance.service" ];
      serviceConfig = {
        DynamicUser = true;
        Restart = "always";
        ExecStart = lib.meta.getExe refresh;
      };
    };

    systemd.services.dashboard-copy = lib.modules.mkIf (cfg.copy != { }) {
      description = "Make the start page's copy box";
      requiredBy = [ "glance.service" ];
      before = [ "glance.service" ];
      partOf = [ "glance.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        RuntimeDirectory = "dashboard-copy";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        ExecStart = lib.meta.getExe makeCopyBox;
      };
    };

    # a key that changes, or is made after boot, reaches the page without a
    # reboot
    systemd.paths.dashboard-copy = lib.modules.mkIf (keyFiles != [ ]) {
      wantedBy = [ "multi-user.target" ];
      pathConfig = {
        PathChanged = keyFiles;
        Unit = "dashboard-copy-reload.service";
      };
    };
    systemd.services.dashboard-copy-reload = lib.modules.mkIf (keyFiles != [ ]) {
      description = "Remake the start page's copy box";
      serviceConfig.Type = "oneshot";
      script = "systemctl try-restart glance.service";
    };

    dotnix = {
      home.sites = {
        home = {
          port = glancePort;
          # the copy box can hold keys, so only your own devices
          protect = cfg.copy != { };
        };
        status.port = gatusPort;
      };
      backup.paths = [ "/var/lib/private/gatus" ];
    };
  };
}
