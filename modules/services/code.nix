# code.<domain>: vscodium in the browser, as you, on one folder of yours. it
# listens on a socket only you and caddy can reach, and caddy lets in only
# your own devices. no telemetry and no ai chat
#
# the editor, its extensions and its terminal see that folder, the programs
# and their own state. the rest of your home, the shared files, your other
# processes and what else runs here are not there for them, since some of
# those would hand out a shell as you: docker, term.<domain>, the nix daemon,
# which trusts you like root
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.dotnix) user;
  inherit (config.dotnix.home) theme;

  cfg = config.dotnix.services.code;

  name = "codium-server";
  home = config.users.users.${user}.home;
  inherit
    (import ./caddy-socket.nix {
      inherit lib pkgs;
      inherit (config.services.caddy) group;
    } name)
    socket
    serviceConfig
    ;

  c = theme.colors;
  p = theme.palette;

  # the dark or light default theme with the stylix colors on top
  colors = {
    "workbench.colorTheme" =
      if config.stylix.polarity == "light" then "Default Light Modern" else "Default Dark Modern";
    "workbench.colorCustomizations" = {
      "editor.background" = c.base00;
      "editor.foreground" = c.base05;
      "editor.lineHighlightBackground" = c.base01;
      "editor.selectionBackground" = c.base02;
      "editorCursor.foreground" = c.base05;
      "editorLineNumber.foreground" = c.base03;
      "editorLineNumber.activeForeground" = c.base04;
      "editorWidget.background" = c.base01;
      "editorGroupHeader.tabsBackground" = c.base00;
      "tab.activeBackground" = c.base00;
      "tab.inactiveBackground" = c.base01;
      "tab.activeBorderTop" = p.accent;
      "tab.border" = c.base00;
      "sideBar.background" = c.base00;
      "sideBar.border" = c.base01;
      "sideBarSectionHeader.background" = c.base00;
      "activityBar.background" = c.base00;
      "activityBar.border" = c.base01;
      "activityBar.foreground" = c.base05;
      "activityBar.inactiveForeground" = c.base03;
      "activityBarBadge.background" = p.accent;
      "activityBarBadge.foreground" = c.base00;
      "titleBar.activeBackground" = c.base00;
      "titleBar.border" = c.base01;
      "statusBar.background" = c.base00;
      "statusBar.border" = c.base01;
      "statusBar.foreground" = c.base04;
      "panel.background" = c.base00;
      "panel.border" = c.base01;
      "terminal.background" = c.base00;
      "terminal.foreground" = c.base05;
      "terminal.ansiBlack" = c.base00;
      "terminal.ansiRed" = c.base08;
      "terminal.ansiGreen" = c.base0B;
      "terminal.ansiYellow" = c.base0A;
      "terminal.ansiBlue" = c.base0D;
      "terminal.ansiMagenta" = c.base0E;
      "terminal.ansiCyan" = c.base0C;
      "terminal.ansiWhite" = c.base05;
      "terminal.ansiBrightBlack" = c.base03;
      "terminal.ansiBrightRed" = c.base08;
      "terminal.ansiBrightGreen" = c.base0B;
      "terminal.ansiBrightYellow" = c.base0A;
      "terminal.ansiBrightBlue" = c.base0D;
      "terminal.ansiBrightMagenta" = c.base0E;
      "terminal.ansiBrightCyan" = c.base0C;
      "terminal.ansiBrightWhite" = c.base07;
      "input.background" = c.base01;
      "input.border" = p.border;
      "dropdown.background" = c.base01;
      "quickInput.background" = c.base01;
      "list.activeSelectionBackground" = c.base02;
      "list.hoverBackground" = c.base01;
      "list.inactiveSelectionBackground" = c.base01;
      "focusBorder" = p.accent;
      "button.background" = p.accent;
      "button.foreground" = c.base00;
      "badge.background" = p.accent;
      "badge.foreground" = c.base00;
      "textLink.foreground" = p.accent;
    };
    "editor.fontFamily" = "'${config.stylix.fonts.monospace.name}', monospace";
    "terminal.integrated.fontFamily" = "'${config.stylix.fonts.monospace.name}', monospace";
  };

  # defaults, so changing them in the settings still works
  server =
    (pkgs.vscodium-server.override {
      settings = {
        "telemetry.telemetryLevel" = "off";
        "chat.disableAIFeatures" = true;
        "workbench.enableExperiments" = false;
        "update.mode" = "none";
        # it's your own machine, so no restricted mode on every folder
        "security.workspace.trust.enabled" = false;
      }
      // lib.attrsets.optionalAttrs (theme != null) colors;
    }).overrideAttrs
      (old: {
        # its settings reach the colors but not the corners
        postInstall =
          (old.postInstall or "")
          + lib.strings.optionalString (theme != null) ''
            cat ${pkgs.writeText "square.css" theme.square} \
              >>$out/lib/vscodium-server/out/vs/code/browser/workbench/workbench.css
          '';
      });

  # its own network, with this end as its router and dns server
  net = {
    link = "ve-code";
    range = "10.213.77.0/30";
    host = "10.213.77.1";
    guest = "10.213.77.2";
  };

  start = pkgs.writeShellScript "${name}-start" ''
    # the shell, git and the rest as home-manager sets them up, without the
    # tokens and keys that programs keep next to that
    ${lib.meta.getExe' pkgs.coreutils "cp"} -dR --no-preserve=mode --remove-destination \
      ${config.home-manager.users.${user}.home-files}/. ${home}
    # its /run is its own. this link follows a switch without a restart
    ${lib.meta.getExe' pkgs.coreutils "ln"} -s /nix/var/nix/profiles/system /run/current-system
    # through a login shell, so its terminals get the path an ssh login gets,
    # like term.<domain>. the socket's folder is the lock: only you and caddy
    # get in
    exec ${lib.meta.getExe pkgs.bashInteractive} -lc 'exec "$@"' ${name} \
      ${lib.meta.getExe server} \
      --socket-path ${socket} \
      --without-connection-token \
      --telemetry-level off \
      --accept-server-license-terms \
      --default-folder ${lib.strings.escapeShellArg cfg.folder}
  '';
in

{
  options.dotnix.services.code = {
    enable = lib.options.mkEnableOption "vscodium in the browser, at code.<domain>";

    folder = lib.options.mkOption {
      type = lib.types.str;
      default = "${home}/code";
      defaultText = lib.options.literalMD "`~/code`";
      description = "The only folder of yours that the editor and its terminal can open.";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    systemd = {
      services = {
        ${name} = {
          description = "VSCodium in the browser";
          wantedBy = [ "multi-user.target" ];
          bindsTo = [ "${name}-net.service" ];
          after = [ "${name}-net.service" ];
          wants = [ "${name}-nix.socket" ];
          serviceConfig = serviceConfig // {
            User = user;
            WorkingDirectory = cfg.folder;
            Restart = "on-failure";
            # the first process has to reap what terminals leave behind
            ExecStart = "${lib.meta.getExe pkgs.tini} -- ${start}";

            # starts from an empty root and adds what it may see
            RootDirectory = "/var/empty";
            TemporaryFileSystem = [
              "/"
              "${home}:mode=1777"
              "/run:mode=1777"
            ];
            BindReadOnlyPaths = [
              "/bin"
              "/etc"
              "/nix"
              "/usr"
              "-/lib64"
              "${pkgs.writeText "resolv.conf" "nameserver ${net.host}\n"}:/etc/resolv.conf"
              "/run/${name}-nix:/nix/var/nix/daemon-socket"
            ];
            BindPaths = [
              "/run/${name}"
              cfg.folder
              "${home}/.vscodium-server"
              # what tools save, like shell history and direnv's allowed folders
              "/var/lib/${name}/cache:${home}/.cache"
              "/var/lib/${name}/local:${home}/.local"
            ];
            StateDirectory = [
              "${name}/cache"
              "${name}/local"
            ];
            StateDirectoryMode = "0700";
            MountAPIVFS = true;
            NetworkNamespacePath = "/run/netns/${name}";
            NoNewPrivileges = true;
            PrivateDevices = true;
            PrivateIPC = true;
            PrivatePIDs = true;
            PrivateTmp = true;
          };
        };

        "${name}-net" = {
          description = "Network of the browser's VSCodium";
          path = [ pkgs.iproute2 ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          # the rule keeps its replies here while an exit node takes the rest
          script = ''
            ip netns add ${name}
            ip link add ${net.link} type veth peer name eth0 netns ${name}
            ip address add ${net.host}/30 dev ${net.link}
            # no ipv6 address, which the firewall rules below don't cover
            ip link set ${net.link} addrgenmode none up
            ip rule add to ${net.range} lookup main priority 5000
            ip -n ${name} address add ${net.guest}/30 dev eth0
            ip -n ${name} link set lo up
            ip -n ${name} link set eth0 addrgenmode none up
            ip -n ${name} route add default via ${net.host}
          '';
          # also clears what a failed start left
          postStop = ''
            ip rule del to ${net.range} lookup main priority 5000 || true
            ip link del ${net.link} || true
            ip netns del ${name} || true
          '';
        };

        # passes nix on to the daemon as a user it doesn't trust, so its
        # builds stay in the daemon's sandbox
        "${name}-nix" = {
          description = "Nix for the browser's VSCodium";
          requires = [ "${name}-nix.socket" ];
          serviceConfig = {
            ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd /nix/var/nix/daemon-socket/socket";
            DynamicUser = true;
          };
        };
      };

      sockets."${name}-nix" = {
        wantedBy = [ "sockets.target" ];
        socketConfig = {
          ListenStream = "/run/${name}-nix/socket";
          SocketUser = user;
          SocketMode = "0600";
        };
      };

      tmpfiles.rules = map (folder: "d ${folder} 0755 ${user} users -") [
        cfg.folder
        "${home}/.vscodium-server"
      ];
    };

    networking = {
      nat = {
        enable = true;
        internalIPs = [ net.range ];
      };

      # it gets dns and the internet, but no service here and no other machine
      # of yours. nix's builds can fetch, so they don't get to the services
      # here either: caddy takes this machine for one of your devices
      firewall = {
        extraCommands = ''
          iptables -w -N code 2>/dev/null || iptables -w -F code
          iptables -w -A code -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN
          for protocol in tcp udp; do
            iptables -w -A code -d ${net.host} -p $protocol --dport 53 -j ACCEPT
          done
          iptables -w -A code -m addrtype --dst-type LOCAL -j REJECT
          for range in 10.0.0.0/8 100.64.0.0/10 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16; do
            iptables -w -A code -d $range -j REJECT
          done
          iptables -w -I INPUT -i ${net.link} -j code
          iptables -w -I FORWARD -i ${net.link} -j code

          ip46tables -w -N nix-builds 2>/dev/null || ip46tables -w -F nix-builds
          for protocol in tcp udp; do
            ip46tables -w -A nix-builds -p $protocol --dport 53 -j RETURN
          done
          ip46tables -w -A nix-builds -m conntrack --ctstate NEW -j REJECT
          ip46tables -w -I OUTPUT -o lo -m owner --gid-owner nixbld -j nix-builds
        '';
        extraStopCommands = ''
          iptables -w -D INPUT -i ${net.link} -j code 2>/dev/null || true
          iptables -w -D FORWARD -i ${net.link} -j code 2>/dev/null || true
          iptables -w -F code 2>/dev/null || true
          iptables -w -X code 2>/dev/null || true
          ip46tables -w -D OUTPUT -o lo -m owner --gid-owner nixbld -j nix-builds 2>/dev/null || true
          ip46tables -w -F nix-builds 2>/dev/null || true
          ip46tables -w -X nix-builds 2>/dev/null || true
        '';
      };
    };

    dotnix.home.sites.code = {
      inherit socket;
      protect = true;
    };
  };
}
