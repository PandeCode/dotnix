# files.<domain> and smb://files.<domain>/files: one folder, in the browser
# and as a network drive, over tailscale only
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib.modules) mkIf;
  inherit (lib.options) mkEnableOption mkOption;
  inherit (lib) types;
  inherit (config.dotnix) user;

  cfg = config.dotnix.services.files;
  office = config.dotnix.services.office;

  port = 8083;
  share = "files";
  filebrowser = lib.meta.getExe pkgs.filebrowser-quantum;
  state = "/var/lib/filebrowser-quantum";
  inherit (config.dotnix.home) theme domain;

  settings = (pkgs.formats.yaml { }).generate "filebrowser.yaml" (
    {
      http = {
        inherit port;
        listen = "127.0.0.1";
        externalUrl = "https://files.${domain}";
        trustProxyHeaders = true;
      }
      // lib.attrsets.optionalAttrs office.enable {
        # where onlyoffice fetches and saves the documents you open
        internalUrl = "http://127.0.0.1:${toString port}";
      };
      server = {
        database = {
          path = "${state}/filebrowser.sqlite";
          # filled in by the service, empty when there is nothing to migrate
          migrateFrom = "$MIGRATE_FROM";
        };
        cacheDir = "/var/cache/filebrowser-quantum";
        disableUpdateCheck = true;
        sources = [
          {
            path = cfg.folder;
            name = "files";
            config.defaultEnabled = true;
          }
        ];
        # group-readable, so services in the users group (navidrome) can read
        # what is uploaded
        filesystem = {
          createFilePermission = "640";
          createDirectoryPermission = "750";
        };
      };
      auth = {
        adminUsername = user;
        # caddy names you in Remote-User; smb still takes the password
        methods.proxy = {
          enabled = true;
          header = "Remote-User";
        };
      };
      frontend = {
        name = "files";
        styling = lib.attrsets.optionalAttrs (theme != null) {
          darkBackground = theme.colors.base00;
          customCSS = toString (
            pkgs.writeText "files.css" ''
              ${theme.import}
              .dark-mode {
                --alt-background: var(--overlay);
                --surfacePrimary: var(--surface);
                --surfaceSecondary: var(--overlay);
                --divider: var(--border);
                --textPrimary: var(--text);
                --textSecondary: var(--muted);
                --iconBackground: var(--surface);
                --activeWhiteIcon: var(--bright);
              }
              :root {
                --primaryColor: var(--accent);
                --blue: var(--accent);
                --dark-blue: var(--accent-hover);
                --red: var(--error);
                --dark-red: var(--error);
                --icon-red: var(--base08);
                --icon-orange: var(--base09);
                --icon-yellow: var(--base0A);
                --icon-green: var(--base0B);
                --icon-blue: var(--base0D);
                --icon-violet: var(--base0E);
              }
              body, input, button, textarea, select {
                font-family: var(--font);
              }
              /* white on the accent is too faint to read */
              input.button, .button--blue, .clickable.active {
                color: var(--bg);
              }
            ''
          );
        };
      };
    }
    // lib.attrsets.optionalAttrs office.enable {
      integrations.office = {
        url = "https://office.${domain}";
        internalUrl = "http://127.0.0.1:${toString config.dotnix.home.sites.office.port}";
      };
    }
  );
in

{
  options.dotnix.services.files = {
    enable = mkEnableOption "a shared folder, at files.<domain> and over smb";

    folder = mkOption {
      type = types.str;
      default = "/srv/files";
    };

    passwordFile = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = ''
        The password of dotnix.user for smb and the browser, read at run time,
        so a secret's path.
        Without it there is no browser, and smb needs one set by hand with
        `sudo smbpasswd -a <user>`.
      '';
    };

    views = mkOption {
      type = types.attrsOf types.str;
      default = { };
      example = {
        papers = "/var/lib/paperless/media/documents/archive";
      };
      description = "Folders of other services, shown read-only and as yours at apps/<name>.";
    };
  };

  config = mkIf cfg.enable {
    # the maintained fork of file browser, which was archived in 2026. the
    # smb password is the browser's too, so no password, no browser
    systemd.services.filebrowser-quantum = mkIf (cfg.passwordFile != null) {
      description = "FileBrowser Quantum";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      environment.FILEBROWSER_CONFIG = settings;
      # set again on every start, so changing the secret changes the login
      script = ''
        FILEBROWSER_ADMIN_PASSWORD=$(cat "$CREDENTIALS_DIRECTORY/password")
        export FILEBROWSER_ADMIN_PASSWORD
        ${lib.strings.optionalString office.enable ''
          FILEBROWSER_ONLYOFFICE_SECRET=$(cat "$CREDENTIALS_DIRECTORY/office")
          export FILEBROWSER_ONLYOFFICE_SECRET
        ''}
        # 2.0 moved from bolt to sqlite. it copies the old database over on
        # the first start, and won't start next to one still named database.db
        if [ -e database.db ]; then
          mv database.db database.db.old
        fi
        if [ -e database.db.old ]; then
          export MIGRATE_FROM=database.db.old
        fi
        if [ ! -s filebrowser.sqlite ]; then
          printf '%s\n' "$FILEBROWSER_ADMIN_PASSWORD" | ${filebrowser} user set ${user} --admin --password
        fi
        # it makes the account for passwords, and such an account refuses the
        # name caddy sends. it can only be changed in the browser, once in
        ${lib.meta.getExe pkgs.sqlite} filebrowser.sqlite "
          update users
          set user_data = cast(json_set(cast(user_data as text), '\$.loginMethod', 'proxy') as blob)
          where username = '${user}'
        "
        exec ${filebrowser}
      '';
      serviceConfig = {
        # as the user, so files from the browser, smb and syncthing have one owner
        User = user;
        Group = "users";
        UMask = "0027";
        StateDirectory = "filebrowser-quantum";
        CacheDirectory = "filebrowser-quantum";
        WorkingDirectory = state;
        LoadCredential = [
          "password:${cfg.passwordFile}"
        ]
        ++ lib.lists.optional office.enable "office:${office.secretFile}";
        Restart = "on-failure";
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        ReadWritePaths = [ cfg.folder ];
      };
      # not onto the root drive when the folder's drive is missing
      unitConfig.RequiresMountsFor = [ cfg.folder ];
    };
    systemd.services.samba-smbd.unitConfig.RequiresMountsFor = [ cfg.folder ];

    systemd.tmpfiles.settings.files.${cfg.folder}.d = {
      inherit user;
      group = "users";
      mode = "0750";
    };

    services.samba = {
      enable = true;
      # names come from blocky, not netbios broadcasts
      nmbd.enable = false;
      winbindd.enable = false;
      settings = {
        global = {
          "server min protocol" = "SMB3";
          "map to guest" = "never";
          # behind the firewall too, in case a port is ever opened wider
          "hosts allow" = "100.64.0.0/10 fd7a:115c:a1e0::/48 127.0.0.1 ::1";
        };
        ${share} = {
          path = cfg.folder;
          "valid users" = user;
          "read only" = "no";
        };
      };
    };

    systemd.services.samba-password = mkIf (cfg.passwordFile != null) {
      description = "Set the smb password of ${user}";
      wantedBy = [ "multi-user.target" ];
      before = [ "samba-smbd.service" ];
      path = [ config.services.samba.package ];
      script = ''
        password=$(cat ${lib.strings.escapeShellArg cfg.passwordFile})
        printf '%s\n%s\n' "$password" "$password" | smbpasswd -s -a ${user}
      '';
      serviceConfig.Type = "oneshot";
    };

    networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [ 445 ];

    # bindfs shows the files as yours without touching the originals, and
    # mounts on first use, once the service has made the folder
    fileSystems = lib.attrsets.mapAttrs' (
      name: source:
      lib.attrsets.nameValuePair "${cfg.folder}/apps/${name}" {
        device = source;
        fsType = "fuse.bindfs";
        options = [
          "ro"
          "allow_other"
          "force-user=${user}"
          "force-group=users"
          "perms=0640:ug+X"
          "x-systemd.automount"
          "nofail"
        ];
      }
    ) cfg.views;
    system.fsPackages = lib.lists.optional (cfg.views != { }) pkgs.bindfs;

    dotnix = {
      home.sites.files = mkIf (cfg.passwordFile != null) { inherit port user; };
      services.dashboard.links."Shared folder" = {
        url = "smb://files.${domain}/${share}";
        description = "Opens it in Files, Finder or the file manager, as ${user} with the smb password";
      };
      # against deleting by mistake; a copy off this drive is still to come
      backup.paths = [
        cfg.folder
        state
      ];
      # each service backs up its own folder
      backup.exclude = lib.lists.optional (cfg.views != { }) "${cfg.folder}/apps";
    };
  };
}
