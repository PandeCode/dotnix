{
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib.modules) mkDefault mkIf mkMerge;

  cfg = config.dotnix.profiles.desktop;
  home = config.home-manager.users.${config.dotnix.user};
in

{
  options.dotnix.profiles.desktop = {
    enable = lib.options.mkEnableOption "my desktop";
    minimal = lib.options.mkEnableOption "only i3, a terminal and librewolf";
  };

  config = mkIf cfg.enable (mkMerge [
    {
      security.rtkit.enable = true;

      services = {
        pipewire = {
          enable = true;
          alsa = {
            enable = true;
            support32Bit = true;
          };
          pulse.enable = true;
        };

        libinput = {
          enable = true;
          touchpad = {
            middleEmulation = true;
            disableWhileTyping = false;
            tapping = true;
            additionalOptions = ''
              Option "PalmDetection" "on"
              Option "TappingButtonMap" "lmr"
            '';
          };
        };

        displayManager.sddm = {
          enable = true;
          package = pkgs.kdePackages.sddm;
          wayland.enable = true;
          theme = "foundry";
          extraPackages = [ pkgs.sddm-foundry-theme ];
        };
      };

      # lets the touchpad tool (home/shawn/scripts/touchpad.sh) turn touchpads
      # off in the kernel, which every session and the console respect
      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="input", KERNEL=="input[0-9]*", ENV{ID_INPUT_TOUCHPAD}=="1", RUN+="${pkgs.coreutils}/bin/chgrp input /sys%p/inhibited", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys%p/inhibited"
      '';

      xdg.portal = {
        enable = true;
        xdgOpenUsePortal = true;
        extraPortals = [
          pkgs.xdg-desktop-portal-gtk
          pkgs.xdg-desktop-portal-termfilechooser
        ];
        # yazi picks the files (home/shawn/files.nix). a session's own
        # portals.conf replaces the common one, so each gets it
        config =
          lib.attrsets.genAttrs [ "niri" "river" ] (_: {
            "org.freedesktop.impl.portal.FileChooser" = "termfilechooser";
          })
          // {
            # sessions without their own portal config, like i3
            common = {
              default = "gtk";
              "org.freedesktop.impl.portal.FileChooser" = "termfilechooser";
            };
          };
      };

      programs.ydotool = mkIf config.dotnix.wayland.enable {
        enable = true;
        group = "users";
      };

      environment = {
        sessionVariables.XKB_DEFAULT_OPTIONS = mkIf config.dotnix.wayland.enable "ctrl:nocaps,grp:win_space_toggle";

        systemPackages = with pkgs; [
          alsa-utils
          libnotify
          networkmanagerapplet
          pavucontrol
          pulseaudio
          sddm-foundry-theme
        ];
      };

      fonts.packages =
        (with pkgs; [
          fira-code
          fira-code-symbols
          libertinus
          liberation_ttf
          noto-fonts
          noto-fonts-cjk-sans
          noto-fonts-color-emoji
        ])
        ++ (with pkgs.nerd-fonts; [
          comic-shanns-mono
          dejavu-sans-mono
          fantasque-sans-mono
          fira-code
          fira-mono
          jetbrains-mono
        ]);

      dotnix = {
        profiles.theme.enable = mkDefault true;
        i3.enable = mkDefault true;
        niri.enable = mkDefault (!cfg.minimal);
        river.enable = mkDefault (!cfg.minimal);
      };
    }

    # the popups on x11, started in home/shawn/wm.nix and colored in
    # home/shawn/theme.nix. these are defaults, the settings window writes over
    # them in ~/.config
    (mkIf config.dotnix.x11.enable {
      programs.xfconf.enable = true;

      environment.etc."xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-notifyd.xml".text = # xml
        ''
          <?xml version="1.0" encoding="UTF-8"?>
          <channel name="xfce4-notifyd" version="1.0">
            <property name="theme" type="string" value="dotnix"/>
            <property name="notify-location" type="string" value="top-right"/>
            <property name="initial-opacity" type="double" value="1.0"/>
            <property name="expire-timeout" type="int" value="10"/>
            <property name="min-width-enabled" type="bool" value="true"/>
            <property name="min-width" type="uint" value="320"/>
            <property name="show-text-with-gauge" type="bool" value="true"/>
            <property name="do-not-disturb" type="bool" value="false"/>
            <property name="gauge-ignores-dnd" type="bool" value="false"/>
            <property name="notification-log" type="bool" value="true"/>
            <property name="log-level" type="string" value="always"/>
            <property name="applications" type="empty">
              <property name="excluded-from-log" type="array">
                <value type="string" value="Tool Ctrl"/>
              </property>
            </property>
          </channel>
        '';
    })

    (mkIf (!cfg.minimal) {
      services.blueman.enable = true;

      # mullvad exit nodes through tailscale, picked with rofi-exit-node.sh.
      # client loosens reverse path filtering so the exit node's replies get
      # in, and the operator can switch nodes without sudo
      services.tailscale = {
        useRoutingFeatures = "client";
        extraSetFlags = [ "--operator=${config.dotnix.user}" ];
      };

      hardware.opentabletdriver.enable = true;

      hardware.bluetooth = {
        enable = true;
        powerOnBoot = true;
        settings = {
          General = {
            Enable = "Source,Sink,Media,Socket";
            # battery levels of headsets; the arch wiki warns it can be buggy
            Experimental = true;
            # faster reconnects, costs some power
            FastConnectable = true;
          };
          Policy.AutoEnable = true;
        };
      };

      # media keys on bluetooth headsets
      systemd.user.services.mpris-proxy = {
        description = "Mpris proxy";
        after = [
          "network.target"
          "sound.target"
        ];
        wantedBy = [ "default.target" ];
        serviceConfig.ExecStart = "${pkgs.bluez}/bin/mpris-proxy";
      };

      boot = {
        plymouth = {
          enable = true;
          theme = "blahaj";
          themePackages = [ pkgs.plymouth-blahaj-theme ];
        };

        consoleLogLevel = 0;
        kernelParams = [
          "quiet"
          "splash"
          "boot.shell_on_fail"
          "loglevel=3"
          "rd.systemd.show_status=false"
          "rd.udev.log_level=3"
          "udev.log_priority=3"
        ];
        loader.timeout = lib.modules.mkForce 4;
      };

      # the portal's own path has none of your scripts
      systemd.user.services.xdg-desktop-portal-wlr.path = [
        "/etc/profiles/per-user/${config.dotnix.user}"
      ];

      # screen sharing under river; the output is set per host
      xdg.portal.wlr.settings.screencast = {
        max_fps = 30;
        exec_before = "disable_notifications.sh";
        exec_after = "enable_notifications.sh";
        chooser_type = "simple";
        chooser_cmd = "${lib.meta.getExe pkgs.slurp} -f 'Monitor: %o' -or";
      };

      programs.nautilus-open-any-terminal = {
        enable = true;
        inherit (home.dotnix.wm) terminal;
      };

      environment.systemPackages = with pkgs; [
        gparted
        linux-wifi-hotspot
        mesa-demos
        nautilus
        virtualglLib
        vulkan-tools
      ];
    })

    # chromium searches firefly's searxng like librewolf does
    # (home/shawn/browsers.nix). home-manager has no policies, these land in
    # /etc/chromium, which ungoogled-chromium reads too
    (mkIf (!cfg.minimal && config.dotnix.home.ca != null) {
      programs.chromium =
        let
          search = "https://search.${config.dotnix.home.domain}";
        in
        {
          enable = true;
          defaultSearchProviderEnabled = true;
          defaultSearchProviderSearchURL = "${search}/search?q={searchTerms}";
          defaultSearchProviderSuggestURL = "${search}/autocompleter?q={searchTerms}";
          extraOpts = {
            DefaultSearchProviderName = "SearXNG";
            DefaultSearchProviderKeyword = "@s";
            DefaultSearchProviderIconURL = "${search}/favicon.ico";
          };
        };
    })
  ]);
}
