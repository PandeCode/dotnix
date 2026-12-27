# novels.<domain>: lightnovel-crawler, which downloads web novels. the ones in
# its Kavita library are looked at twice a day for new chapters and put in the
# light novels folder as epubs, one per volume, for kavita to read from. it
# has accounts, but only your devices get in, so / signs you in as its admin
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

  cfg = config.dotnix.services.novels;
  package = pkgs.lightnovel-crawler;

  port = 8099;
  state = "/var/lib/lncrawl";
  server = "http://127.0.0.1:${toString port}";
  api = "${server}/api";
  password = "${state}/password";
  # the page at /, which holds a login for as long as the server runs
  signIn = "/run/novels";

  # these win over what is set in the app; everything else is the app's
  settings = {
    app.admin_email = "admin";
    server = {
      base_url = "https://novels.${home.domain}";
      token_expiry_minutes = 60 * 24 * 365;
      # no end to how long a login can be renewed
      session_max_lifetime_minutes = 0;
    };
    crawler.can_use_browser = false;
    translator.enabled = false;
  };

  # ant design keeps its colors in css variables, under a class it makes up
  css = pkgs.writeText "dotnix.css" ''
    ${theme.import}
    [class*="css-var-"] {
      --ant-font-family: var(--font) !important;
      --ant-font-family-code: var(--mono) !important;
      --ant-color-bg-base: var(--bg) !important;
      --ant-color-bg-layout: var(--bg) !important;
      --ant-color-bg-container: var(--surface) !important;
      --ant-color-bg-elevated: var(--raised) !important;
      --ant-color-bg-spotlight: var(--raised) !important;
      --ant-color-border: var(--border) !important;
      --ant-color-border-secondary: var(--border) !important;
      --ant-color-split: var(--border) !important;
      --ant-color-text: var(--text) !important;
      --ant-color-text-heading: var(--bright) !important;
      --ant-color-text-secondary: var(--soft) !important;
      --ant-color-text-tertiary: var(--muted) !important;
      --ant-color-text-description: var(--muted) !important;
      --ant-color-icon: var(--muted) !important;
      --ant-color-primary: var(--accent) !important;
      --ant-color-primary-hover: var(--accent-hover) !important;
      --ant-color-primary-active: var(--accent) !important;
      --ant-color-primary-bg: var(--accent-soft) !important;
      --ant-color-primary-border: var(--accent) !important;
      --ant-color-link: var(--accent) !important;
      --ant-color-link-hover: var(--accent-hover) !important;
      --ant-color-info: var(--info) !important;
      --ant-color-success: var(--ok) !important;
      --ant-color-warning: var(--warn) !important;
      --ant-color-error: var(--error) !important;
    }
    body, .ant-layout, .ant-layout-content {
      background: var(--bg) !important;
    }
    [class*="_siderInner_"] {
      background: var(--surface) !important;
    }
    body, h1, h2, h3, h4, h5, h6, textarea {
      font-family: var(--font) !important;
    }
    /* white on the accent is too faint to read */
    .ant-btn-variant-solid:not(:disabled) {
      color: var(--bg) !important;
    }
    /* its menu is a list of links, which the theme marks as leading out */
    li a:not([class])::after {
      content: none;
    }
  '';

  # its own two greens and two blues, with or without an alpha
  recolor = pkgs.writeText "recolor.pl" ''
    my %role = (a9d134 => "accent", "1d6a3c" => "accent", "009587" => "accent",
      "1255a0" => "info", "6fe3c8" => "info", "8dc5f8" => "info");
    my $hex = join "|", keys %role;
    while (<>) {
      s{#($hex)([0-9a-f]{2})?\b}{
        my $alpha = defined $2 ? hex($2) / 255 : 1;
        "rgb(from var(--$role{$1}) r g b / $alpha)"
      }ge;
      print;
    }
  '';

  # its web page, without fonts from google, an avatar looked up at gravatar
  # and the service worker that would keep serving an old page
  page = pkgs.runCommand "novels-page-${package.version}" { } ''
    cp -r --no-preserve=mode ${package}/${pkgs.python3.sitePackages}/lncrawl/server/web $out
    sed -i '/fonts\.\(googleapis\|gstatic\)\.com/d; s|<script id="vite-plugin-pwa[^>]*></script>||' $out/index.html
    sed -i 's|@import *"https://fonts[^"]*" *;||g' $out/assets/*.css
    sed -i 's|https://www\.gravatar\.com/|/|' $out/assets/*.js
    rm $out/sw.js $out/registerSW.js
    ${lib.strings.optionalString (theme != null) ''
      ${lib.meta.getExe pkgs.perl} -i ${recolor} $out/assets/*.css
      cp ${css} $out/dotnix.css
      substituteInPlace $out/index.html \
        --replace-fail '</head>' '<link rel="stylesheet" href="/dotnix.css"></head>'
    ''}
  '';

  # what both scripts below start with
  client = ''
    for _ in $(seq 300); do
      curl -sf ${server}/health -o /dev/null && break
      sleep 1
    done
    token=$(jq -n --rawfile p ${password} '{email: "admin", password: $p}' |
      curl -sf -H 'Content-Type: application/json' -d @- ${api}/auth/login | jq -er .token)
    get() { curl -sf -H "Authorization: Bearer $token" "${api}/$1"; }
    post() { curl -sf -H "Authorization: Bearer $token" -H 'Content-Type: application/json' -d "$2" "${api}/$1"; }
    library() { get library/my/list | jq -r '.[] | select(.name == "Kavita") | .id'; }
  '';

  seed = pkgs.writeShellApplication {
    name = "novels-seed";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      ${client}
      [ -n "$(library)" ] || post library '{
        "name": "Kavita",
        "description": "Checked for new chapters twice a day and sent to books.${home.domain}"
      }' >/dev/null
      echo "<meta http-equiv=\"refresh\" content=\"0; url=/?authToken=$token\">" >${signIn}/index.html
    '';
  };

  update = pkgs.writeShellApplication {
    name = "novels-update";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.findutils
      pkgs.jq
    ];
    text = ''
      ${client}

      # starts a job and waits for its end; fails if the job did
      run() {
        local id job
        id=$(post "job/create/$1" "$2" | jq -er .id) || return 1
        while job=$(get "job/$id"); do
          if jq -e .is_done <<<"$job" >/dev/null; then
            # 2 is its JobStatus.SUCCESS
            jq -e '.status == 2' <<<"$job" >/dev/null
            return
          fi
          sleep 5
        done
        return 1
      }

      # every item of a list it gives out in pages of at most 100
      all() {
        local offset=0 page
        while page=$(get "$1?limit=100&offset=$offset"); do
          jq -c '.items[]' <<<"$page"
          offset=$((offset + 100))
          [ "$offset" -lt "$(jq .total <<<"$page")" ] || return 0
        done
        return 1
      }

      # a volume is made again only when its chapters changed: koreader knows
      # a book by its content and loses your place in a new one
      update() {
        local id=$1 title=$2 url=$3
        local done=kavita/$id chapters volumes volume serial have epub name folder
        run fetch-novels "$(jq -n --arg u "$url" '{urls: [$u], full: false}')" ||
          echo "$title: could not look for new chapters" >&2
        run fetch-missing "{\"novel_id\": \"$id\"}" ||
          echo "$title: some chapters did not download" >&2
        chapters=$(all "novel/$id/chapters") || return 1
        volumes=$(get "novel/$id/volumes" | jq -r '.[] | "\(.id) \(.serial)"') || return 1

        # its folder for good, so a new title doesn't split it and another
        # novel with the same one stays apart
        if [ ! -s "$done/name" ]; then
          [ ! -e "${cfg.folder}/$title" ] || title="$title (''${id%%-*})"
          echo "$title" >"$done/name" || return 1
        fi
        name=$(cat "$done/name") || return 1
        folder="${cfg.folder}/$name"
        mkdir -p "$folder" || return 1

        while read -r volume serial; do
          have=$(jq -r --arg v "$volume" 'select(.volume_id == $v and .is_available) | "\(.id) \(.title)"' <<<"$chapters")
          [ -n "$have" ] || continue
          [ "$have" != "$(cat "$done/$serial" 2>/dev/null)" ] || continue
          run make-artifacts "{\"novel_id\": \"$id\", \"formats\": [\"epub\"], \"volume\": $serial}" || return 1
          epub=$(get "novel/$id/artifacts?volume=$serial" | jq -er '.[] | select(.format == "epub") | .output_file') || return 1
          # moved, so there is only one, in two steps, so kavita never sees half
          install -m 660 "$epub" "$folder/.new" || return 1
          mv "$folder/.new" "$folder/$name - Volume $(printf %03d "$serial").epub" || return 1
          echo "$have" >"$done/$serial" || return 1
          rm "./''${epub:?}" || return 1
          echo "$name: volume $serial"
        done <<<"$volumes"
      }

      cd ${state}
      library=$(library)
      if [ -z "$library" ]; then
        echo "there is no library called Kavita"
        exit
      fi
      novels=$(all "library/$library/novels" | jq -r '
        # what windows and samba take in a name, and short enough for a file
        (.title | gsub("[ /\\\\:*?\"<>|[:cntrl:]]+"; " ") | gsub("^[ .]+"; "")
          | until(utf8bytelength <= 180; .[:-1]) | gsub("[ .]+$"; "")) as $title
        | [.id, if $title == "" then .id else $title end, .url]
        | @tsv')

      failed=0
      while IFS=$'\t' read -r id title url; do
        [ -n "$id" ] || continue
        # new ones right away, the rest when their last look is 12 hours old
        [ -z "$(find "kavita/$id/checked" -mmin -720 2>/dev/null)" ] || continue
        mkdir -p "kavita/$id"
        if ! update "$id" "$title" "$url"; then
          echo "$title: failed" >&2
          failed=1
        fi
        touch "kavita/$id/checked"
      done <<<"$novels"
      exit "$failed"
    '';
  };

in

{
  options.dotnix.services.novels = {
    enable = mkEnableOption "lightnovel-crawler, at novels.<domain>";

    folder = mkOption {
      type = types.str;
      default =
        if config.dotnix.services.files.enable then
          "${config.dotnix.services.files.folder}/light-novels"
        else
          "/srv/light-novels";
      defaultText = lib.literalExpression ''"''${files.folder}/light-novels" with dotnix.services.files, else "/srv/light-novels"'';
      description = "Where the epubs go, a folder per novel. Kavita reads its light novels from here.";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    # its definitions of sites come with python code
    dotnix.sandbox = {
      lncrawl = { };
      novels-dump.user = "lncrawl";
      novels-seed.user = "lncrawl";
      novels-update = {
        user = "lncrawl";
        inherit (cfg) folder;
        ports = [ port ];
      };
    };

    systemd.services.lncrawl = {
      description = "Lightnovel Crawler";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      environment = {
        HOME = state;
        LNCRAWL_DATA_PATH = state;
        # instead of downloading them, code and all, on every start
        LNCRAWL_SPECS_PATH = "${pkgs.lncrawl-sources}";
      };

      # it keeps its settings, and the key its logins are signed with, in one
      # file that it writes back on every start
      preStart = ''
        umask 0077
        cd ${state}
        [ -s password ] || head -c 32 /dev/urandom | base64 -w0 >password
        [ -s config.json ] || echo '{}' >config.json
        ${lib.meta.getExe pkgs.jq} --rawfile p password \
          --argjson ours ${lib.strings.escapeShellArg (builtins.toJSON settings)} \
          '. * $ours | .app.admin_password = $p' config.json >config.json.new
        mv config.json.new config.json
      '';

      serviceConfig = {
        ExecStart = "${lib.meta.getExe package} server --host 127.0.0.1 --port ${toString port}";
        StateDirectory = "lncrawl";
        StateDirectoryMode = "0750";
        UMask = "0027";
        Restart = "on-failure";
      };
    };

    systemd.services.novels-seed = {
      description = "Sign in to Lightnovel Crawler and make its Kavita library";
      wantedBy = [ "lncrawl.service" ];
      after = [ "lncrawl.service" ];
      partOf = [ "lncrawl.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        # caddy serves the page with the login in it
        Group = config.services.caddy.group;
        UMask = "0027";
        RuntimeDirectory = "novels";
        RuntimeDirectoryMode = "0750";
        ExecStart = lib.meta.getExe seed;
      };
    };

    systemd.services.novels-update = {
      description = "Get new chapters and send them to Kavita";
      requires = [ "lncrawl.service" ];
      after = [
        "lncrawl.service"
        "novels-seed.service"
      ];
      # a switch would wait for it, and a new novel can take hours
      restartIfChanged = false;
      serviceConfig = {
        Type = "oneshot";
        ReadWritePaths = [ state ];
        # so you can delete and move them in the shared folder
        UMask = "0007";
        # stopped with the server, the next run goes on from there
        SuccessExitStatus = "SIGTERM";
        ExecStart = lib.meta.getExe update;
      };
    };

    # its database can't be copied while it runs
    systemd.services.novels-dump = {
      description = "Copy Lightnovel Crawler's database for the backup";
      serviceConfig = {
        Type = "oneshot";
        ReadWritePaths = [ state ];
        UMask = "0077";
        ExecStart = ''${lib.meta.getExe pkgs.sqlite} ${state}/sqlite.db ".backup ${state}/backup.db"'';
      };
    };

    # looks for novels added since; it leaves the rest alone most of the time
    systemd.timers.novels-update = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "15min";
        OnUnitInactiveSec = "15min";
      };
    };

    dotnix = {
      home.sites.novels = {
        inherit port;
        protect = true;
        ownPages = true;
        extraConfig = ''
          header Content-Security-Policy "default-src 'self'; style-src 'self' 'unsafe-inline' https://theme.${home.domain}; font-src 'self' data: https://theme.${home.domain}; img-src 'self' https: data: blob:"
          # a login would stay in the log, also as the page a request came from
          header Referrer-Policy strict-origin
          @token query authToken=*
          log_skip @token
          @signin `path('/', '/login') && !query({'authToken': '*'})`
          handle @signin {
            root * ${signIn}
            rewrite * /
            header Cache-Control no-store
            file_server
          }
          @page not path /api /api/* /static/*
          handle @page {
            root * ${page}
            try_files {path} /index.html
            file_server
          }
        '';
      };
      notify.units = [ "novels-update" ];
      backup = {
        # chapters can be downloaded again
        paths = [
          "${state}/backup.db"
          # what each volume was made from, so a restore doesn't make them again
          "${state}/kavita"
        ];
        before = [ "novels-dump" ];
      };
    };
  };
}
