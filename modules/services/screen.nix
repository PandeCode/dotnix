# the desktop you are logged into, over vnc on tailscale only. it shows the
# x session that is already running, not a new one, so it is there only
# while you are logged in; screen.login logs you in at boot to keep it
# there. `vncviewer <machine>` from any of your machines
{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (config.dotnix) user;

  cfg = config.dotnix.services.screen;

  port = 5900;
  passwd = "/run/screen-password/passwd";
in

{
  options.dotnix.services.screen = {
    enable = lib.options.mkEnableOption "x0vncserver, the logged-in x desktop over vnc";
    login = lib.options.mkEnableOption "logging in at boot and locking straight away, so after a reboot vnc has a desktop to show";
  };

  # your desktop, so without a password it doesn't run at all
  config = lib.modules.mkIf (cfg.enable && config.dotnix.home.passwordFile != null) {
    # vnc wants the password in its own file, readable by the server, which
    # runs as you. vnc only looks at the first 8 characters
    systemd.services.screen-password = {
      description = "Turn dotnix.home.passwordFile into a vnc password file";
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = user;
        RuntimeDirectory = "screen-password";
        RuntimeDirectoryMode = "0700";
        LoadCredential = "password:${config.dotnix.home.passwordFile}";
      };
      # it reads one line and sops leaves the newline off
      script = ''
        { cat "$CREDENTIALS_DIRECTORY/password"; echo; } | ${pkgs.tigervnc}/bin/vncpasswd -f >${passwd}
      '';
    };

    # starts and stops with the x session, which hands it DISPLAY
    systemd.user.services.screen = {
      description = "Share the x desktop over vnc";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      unitConfig.ConditionUser = user;
      serviceConfig = {
        ExecStart = lib.strings.escapeShellArgs [
          "${pkgs.tigervnc}/bin/x0vncserver"
          "-rfbport"
          port
          "-rfbauth"
          passwd
          "-SecurityTypes"
          "VncAuth"
          # a second viewer joins instead of kicking the first
          "-AlwaysShared"
        ];
        Restart = "on-failure";
      };
    };

    # the login screen is wayland, so vnc can't show it. sddm logs you in once
    # at boot and the desktop locks before anything else, so the screen and
    # vnc both ask for your password. logging out still goes back to the
    # login screen, and the next session locks too
    services.displayManager.autoLogin = lib.modules.mkIf cfg.login {
      enable = true;
      inherit user;
    };

    systemd.user.services.screen-lock = lib.modules.mkIf cfg.login {
      description = "Lock the x desktop as soon as it starts";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      unitConfig.ConditionUser = user;
      serviceConfig.ExecStart = lib.strings.escapeShellArgs [
        "${config.programs.i3lock.package}/bin/i3lock"
        "--nofork"
        "--color=000000"
      ];
    };

    networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
      port
    ];
  };
}
