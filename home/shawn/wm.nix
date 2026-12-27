{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  inherit (config.dotnix.wm) terminal explorer;

  rofiClip = ''rofi -modi "clipboard:greenclip print" -show clipboard -run-command '{cmd}' -theme /tmp/launcher.rasi'';
  greenclip = {
    copy = rofiClip;
    # i3 runs binds through sh, so && works without a wrapper
    paste = ''${rofiClip} && sleep 0.5 && xdotool type "$(xclip -o -selection clipboard)"'';
    restart = "pkill greenclip && greenclip clear && greenclip daemon";
  };

  # rofi-emoji reads a single database, so the rest of unicode goes in
  # after its emoji
  unicode =
    pkgs.runCommandLocal "rofi-unicode" { nativeBuildInputs = [ pkgs.gawk ]; }
      # bash
      ''
        ucd=${pkgs.unicode-character-database}/share/unicode
        emoji=${pkgs.rofi-emoji}/share/rofi-emoji/all_emojis.txt
        {
          cat $emoji
          LC_ALL=C awk -f ${./scripts/unicode-rows.awk} $ucd/Blocks.txt $emoji $ucd/UnicodeData.txt
        } >$out
      '';

  chord = mods: key: { inherit mods key; };
  bind = mods: key: exec: { inherit mods key exec; };
  locked = mods: key: exec: {
    inherit mods key exec;
    locked = true;
  };

  # same key, same action in every session, with the program that fits it
  sessionBinds = [
    (bind [ "Super" ] "b" {
      x11 = "boomer";
      wayland = "woomer";
    })
    (bind [ "Super" ] "n" {
      x11 = "${pkgs.xfce4-notifyd}/bin/xfce4-notifyd-config";
      wayland = "swaync-client -t -sw";
    })
    (bind [ "Super" "Shift" ] "n" {
      x11 = "close_notifications.sh";
      wayland = "swaync-client -C";
    })
    (bind [ "Super" ] "v" {
      x11 = greenclip.copy;
      wayland = "rofi-clip.sh";
    })
    (bind [ "Super" "Shift" ] "v" {
      x11 = greenclip.paste;
      wayland = "rofi-clip-more.sh";
    })
    (bind [ "Super" "Ctrl" "Shift" ] "c" {
      x11 = "xcolor -s clipboard";
      wayland = "hyprpicker -a";
    })
  ];

  forSession = session: map (b: b // { exec = b.exec.${session}; }) sessionBinds;

  # h j k l for left, down, up and right: focus-left and so on
  hjkl =
    prefix: mods:
    lib.attrsets.mapAttrs' (d: key: lib.attrsets.nameValuePair "${prefix}-${d}" (chord mods key)) {
      left = "h";
      down = "j";
      up = "k";
      right = "l";
    };
in

{
  dotnix.wm = {
    terminal = "ghostty";
    shell = "fish";
    # +new-window asks the running ghostty for the window, -e and all, so
    # it opens as fast as a new terminal
    explorer = "${terminal} +new-window --title=Files -e yazi";

    # no -e: it would start a new ghostty instead of a window of the
    # running one, and ghostty starts the shell itself
    startup = [
      terminal
    ]
    ++ lib.lists.optional osConfig.services.blueman.enable "blueman-applet"
    ++ [
      "nm-applet --indicator"
      "playerctld daemon"
    ];

    binds = [
      (bind [ "Super" ] "Return" terminal)
      (bind [ "Super" ] "e" explorer)
      (bind [ "Super" "Shift" ] "g" "gif.sh")
      (bind [ "Super" ] "r" "_tool_riot")
      (bind [ "Super" ] "i" "info")
      (bind [ "Super" "Ctrl" ] "c" "_tool_clip")
      # everything in the logo menu and the tools, to find by typing
      (bind [ "Super" ] "p" "rofi-menu.sh all")
      (bind [ "Super" "Shift" ] "c" "rofi-calc.sh")
      (bind [ "Super" "Shift" ] "e" "rofi -modi emoji -show emoji -emoji-file ${unicode}")
      (bind [ "Super" "Shift" ] "b" "rofi-rbw")
      (bind [ "Super" "Ctrl" ] "v" "clipimg.sh")
      (bind [ "Super" "Ctrl" ] "o" "clipocr")
      (bind [ "Super" "Ctrl" ] "t" "cliptrans")
      (bind [ "Super" ] "Print" "screenshot screen")
      (bind [ "Super" "Shift" ] "Print" "screenshot area")
      (bind [ "Super" "Ctrl" ] "r" "record screen")
      (bind [ "Super" "Shift" ] "r" "record area")
      (bind [ "Super" "Shift" ] "p" "lock")
      (bind [ "Super" "Shift" ] "equal" "display-scale in")
      (bind [ "Super" "Shift" ] "minus" "display-scale out")
      (bind [ "Super" "Shift" ] "0" "display-scale reset")
      (bind [ "Super" ] "t" "touchpad toggle")
      (bind [ ] "XF86TouchpadToggle" "touchpad toggle")
      (bind [ "Alt" ] "space" "rofi-run.sh")
      (bind [ "Alt" "Shift" ] "space" "rofi-run-pr.sh")
      # the menu on the nixos logo in waybar
      (bind [ "Super" ] "Escape" "rofi-menu.sh")

      (bind [ ] "XF86AudioPlay" "_tool_ctrl media toggle")
      (bind [ ] "XF86AudioNext" "_tool_ctrl media next")
      (bind [ ] "XF86AudioPrev" "_tool_ctrl media prev")

      (locked [ ] "XF86AudioMute" "_tool_ctrl vol mute")
      (locked [ ] "XF86AudioRaiseVolume" "_tool_ctrl vol up")
      (locked [ ] "XF86AudioLowerVolume" "_tool_ctrl vol down")
      (locked [ ] "XF86AudioMicMute" "_tool_ctrl mic mute")
      (locked [ ] "XF86MonBrightnessUp" "_tool_ctrl light up")
      (locked [ ] "XF86MonBrightnessDown" "_tool_ctrl light down")
    ];

    actions = {
      quit = chord [ "Super" "Shift" ] "q";
      close = chord [ "Alt" ] "F4";
      fullscreen = chord [ "Super" ] "f";
      float = chord [ "Super" "Shift" ] "f";
      narrower = chord [ "Super" "Ctrl" ] "h";
      wider = chord [ "Super" "Ctrl" ] "l";
      reload = chord [ "Super" "Ctrl" "Shift" ] "r";
    }
    // hjkl "focus" [ "Super" ]
    // hjkl "move" [
      "Super"
      "Shift"
    ]
    // hjkl "focus-monitor" [
      "Super"
      "Alt"
    ]
    // hjkl "move-to-monitor" [
      "Super"
      "Shift"
      "Alt"
    ];

    workspaces = {
      focus = [ "Super" ];
      move = [
        "Super"
        "Shift"
      ];
    };

    rules = {
      float = [
        # window types from dwm
        "DIALOG"
        "UTILITY"
        "TOOLBAR"
        "SPLASH"
        "_KDE_NET_WM_WINDOW_TYPE_OVERRIDE"
        "_NET_WM_WINDOW_TYPE_NORMAL"

        "vimb"
        "Pqiv"
        "feh"
        "nsxiv"
        "hyprbind"
        "dragon-drop"
        "yazi.picker"

        "title:Blender Preferences"
        "title:Picture-in-picture"

        "org.pulseaudio.pavucontrol"
        ".blueman-manager-wrapped"
        "blueman-manager"

        # zoom
        "annotate_toolbar"
      ];

      pin = [
        "title:Picture-in-picture"
        "Pqiv"
        "hyprbind"
        "feh"
      ];

      noblur = [
        "firefox"
        "Google-chrome"
        "Pqiv"
        "feh"
      ];

      noshadow = [
        "zen-twilight"
        "title:Picture-in-picture"
      ];

      noborder = [
        "zen-twilight"
        "title:Picture-in-picture"
        "Pqiv"
        "feh"
      ];

      workspaces = {
        "1" = [
          "St"
          "st"
          "ghostty"
          "alacritty"
          "kitty"
          "st-256color"
        ];
        "2" = [
          "Browser"
          "Firefox"
          "Google-chrome"
          "Opera"
          "Navigator"
          "zen-twilight"
        ];
        "3" = [
          "ModernGL"
          "Emacs"
          "emacs"
          "neovide"
          "Code"
          "Code - Insiders"
          "Blender"
        ];
        "4" = [
          "Unity"
          "unityhub"
          "UnityHub"
          "zoom"
        ];
        "5" = [
          "Spotify"
          "vlc"
        ];
        "6" = [
          "Mail"
          "Thunderbird"
          "betterbird"
        ];
        "7" = [
          "riotclientux.exe"
          "leagueclient.exe"
          "Zenity"
          "zenity"
          "wine"
          "wine.exe"
          "explorer.exe"
        ];
      };
    };

    x11 = {
      startup = [
        "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1"
        "xmodmap ~/.Xmodmap"
        "greenclip daemon"
        # gdk-pixbuf needs librsvg's loader for the svg icons. the package stays
        # out of the profile: its dbus service would take notifications on
        # wayland too
        "env GDK_PIXBUF_MODULE_FILE=${pkgs.librsvg}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache ${pkgs.xfce4-notifyd}/lib/xfce4/notifyd/xfce4-notifyd"
        "wall last"
        "picom -b"
      ];

      binds = forSession "x11" ++ [
        (bind [ "Super" "Ctrl" "Shift" ] "v" greenclip.restart)
      ];
    };

    wayland = {
      startup = [
        "wl-paste --type text --watch cliphist store"
        "wl-paste --type image --watch cliphist store"
        "awww-daemon"
        "wall last"
        "sunsetr"
      ];

      binds = forSession "wayland";
    };
  };
}
