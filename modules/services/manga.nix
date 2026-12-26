# manga.<domain>: suwayomi, a server that runs mihon (tachiyomi) extensions.
# it keeps the library, fetches new chapters and remembers your place, for
# its own web page and for apps like aidoku. nixpkgs' module writes the whole
# config on every start, which drops the extension stores added in the app,
# so this one only passes the settings it cares about
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib.options) mkEnableOption mkOption;
  inherit (lib) types;
  inherit (config.dotnix) home;
  inherit (home) theme;

  cfg = config.dotnix.services.manga;
  package = pkgs.suwayomi-server;

  port = 8098;
  state = "/var/lib/suwayomi";
  downloads = "${cfg.folder}/downloads";
  local = "${cfg.folder}/local";

  # these win over what is set in the app; everything else is the app's
  settings = {
    rootDir = state;
    ip = "127.0.0.1";
    inherit port;
    downloadsPath = downloads;
    localSourcePath = local;
    downloadAsCbz = true;
    # the page below, instead of one it downloads from github
    webUIFlavor = "CUSTOM";
    initialOpenInBrowserEnabled = false;
    systemTrayEnabled = false;
    # the browser some extensions open pages in. it is a download that only
    # runs on other distros
    kcefEnabled = false;
  };

  # the web page that comes in the jar, with the theme's fonts
  page = pkgs.runCommand "suwayomi-page-${package.version}" { nativeBuildInputs = [ pkgs.unzip ]; } ''
    unzip -q ${package.src} WebUI.zip
    unzip -q WebUI.zip -d $out
    ${lib.strings.optionalString (theme != null) ''
      substituteInPlace $out/index.html \
        --replace-fail '</head>' '<link rel="stylesheet" href="${theme.url}"></head>'
    ''}
  '';

  # one of its own custom themes, in the shape its theme editor saves
  scheme = p: {
    palette = {
      primary.main = p.accent;
      secondary.main = p.keyword;
      error.main = p.error;
      warning.main = p.warn;
      info.main = p.info;
      success.main = p.ok;
      background = {
        default = p.bg;
        paper = p.surface;
      };
      text = {
        primary = p.text;
        secondary = p.muted;
      };
      divider = p.border;
    };
  };
  themes = pkgs.writeText "suwayomi-themes.json" (
    builtins.toJSON {
      dotnix = {
        id = "dotnix";
        isCustom = true;
        muiTheme = {
          colorSchemes = {
            dark = scheme theme.palette;
            light = scheme config.dotnix.profiles.theme.palettes.light;
          };
          typography.fontFamily = "var(--font)";
        };
      };
    }
  );

  # the page keeps its settings in the server, as webUI_<name>
  seed = pkgs.writeShellApplication {
    name = "manga-seed";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      api=http://127.0.0.1:${toString port}/api
      for _ in $(seq 300); do
        curl -sf "$api/v1/settings/about" >/dev/null && break
        sleep 1
      done

      call() {
        curl -sf -H 'Content-Type: application/json' -d @- "$api/graphql" |
          jq -e 'if .errors then error(.errors[0].message) else .data end'
      }

      metas=$(jq -n '{query: "{ metas { nodes { key value } } }"}' | call |
        jq '.metas.nodes | from_entries')

      # new colors on every start, next to themes made in the app, unless
      # those are so many that it stores them in pieces. the rest only once,
      # so what you pick in the app stays
      jq -n --argjson have "$metas" --slurpfile ours ${themes} '
        ({webUI_appTheme: "dotnix", webUI_serverInformAvailableUpdate: "false", webUI_webUIInformAvailableUpdate: "false"} + $have) as $once
        | $once
        + if $have.webUI_customThemes_length then {}
          else {webUI_customThemes: ($have.webUI_customThemes // "{}" | fromjson + $ours[0] | tojson)} end
        | with_entries(select(.value != $have[.key]))
        | {
            query: "mutation ($metas: [MetaInput!]!) { setGlobalMetas(input: {metas: $metas}) { metas { key } } }",
            variables: {metas: to_entries}
          }' | call >/dev/null
    '';
  };
in

{
  options.dotnix.services.manga = {
    enable = mkEnableOption "suwayomi, at manga.<domain>";

    folder = mkOption {
      type = types.str;
      default =
        if config.dotnix.services.files.enable then
          "${config.dotnix.services.files.folder}/manga"
        else
          "/srv/manga";
      defaultText = lib.literalExpression ''"''${files.folder}/manga" with dotnix.services.files, else "/srv/manga"'';
      description = "Where downloaded chapters go, in downloads, and where your own manga is read from, in local.";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    # extensions are other people's code
    dotnix.sandbox.suwayomi = { inherit (cfg) folder; };

    systemd.services.suwayomi = {
      description = "Suwayomi manga server";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      environment = {
        HOME = state;
        # gives memory back after a library update, like its docker image:
        # https://github.com/Suwayomi/Suwayomi-Server-docker/blob/main/Dockerfile
        MALLOC_ARENA_MAX = "2";
        JDK_JAVA_OPTIONS = lib.strings.concatStringsSep " " (
          [
            "-XX:TrimNativeHeapInterval=60000"
            "-XX:G1PeriodicGCInterval=300000"
            "-XX:MaxHeapFreeRatio=30"
            "-XX:MinHeapFreeRatio=10"
          ]
          ++ lib.attrsets.mapAttrsToList (
            name: value:
            "-Dsuwayomi.tachidesk.config.server.${name}=${
              if lib.isBool value then lib.boolToString value else toString value
            }"
          ) settings
        );
      };

      # it ignores folders that don't exist and downloads into its state
      preStart = ''
        mkdir -p ${
          lib.strings.escapeShellArgs [
            downloads
            local
          ]
        }
        ln -sfn ${page} ${state}/webUI
      '';

      serviceConfig = {
        ExecStart = lib.meta.getExe package;
        StateDirectory = "suwayomi";
        StateDirectoryMode = "0750";
        # so you can delete chapters from the shared folder
        UMask = "0007";
        Restart = "on-failure";
        # java exits with 143 when it is told to stop
        SuccessExitStatus = 143;
      };
    };

    systemd.services.manga-seed = lib.modules.mkIf (theme != null) {
      description = "Set Suwayomi's theme";
      wantedBy = [ "suwayomi.service" ];
      after = [ "suwayomi.service" ];
      partOf = [ "suwayomi.service" ];
      serviceConfig = {
        Type = "oneshot";
        # active, so a switch with new colors runs it again
        RemainAfterExit = true;
        DynamicUser = true;
        ExecStart = lib.meta.getExe seed;
      };
    };

    dotnix = {
      home.sites.manga = {
        inherit port;
        # no login of its own, so apps on your devices need none either
        protect = true;
        # whoever can ask it can install extensions
        ownPages = true;
        # the page would also get fonts from google
        extraConfig = ''
          header Content-Security-Policy "style-src 'self' 'unsafe-inline' https://theme.${home.domain}; font-src 'self' data: https://theme.${home.domain}"
        '';
      };
      backup = {
        # its own nightly backups of the library, categories, progress and
        # settings; the live database can't be copied while it runs
        paths = [ "${state}/backups" ];
        # chapters can be downloaded again
        exclude = [ downloads ];
      };
    };
  };
}
