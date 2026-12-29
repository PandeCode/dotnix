{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  inherit (config.dotnix.wm) terminal;
  p = config.dotnix.theme.palette;

  # file choosers hand over file:// urls, and sometimes a file instead of
  # its directory
  open-tui = pkgs.writeShellApplication {
    name = "open-tui";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      tool=$1
      location=''${2#"file://"}
      if [[ ! -e $location ]]; then
        location=$(dirname "$location")
      fi
      exec ${terminal} -e "$tool" "$location"
    '';
  };

  inTerminal = name: command: {
    inherit name;
    exec = ''${terminal} --title="${name}" -e ${command}'';
    icon = "utilities-terminal";
    terminal = false;
    type = "Application";
    categories = [
      "System"
      "Utility"
    ];
  };
in

lib.modules.mkIf osConfig.dotnix.profiles.apps.enable {
  programs = {
    vesktop = {
      enable = true;
      settings = {
        appBadge = false;
        arRPC = true;
        checkUpdates = false;
        customTitleBar = false;
        disableMinSize = true;
        discordBranch = "stable";
        hardwareAcceleration = true;
        minimizeToTray = false;
        splashBackground = p.bg;
        splashColor = p.text;
        splashTheming = true;
        staticTitle = true;
        tray = false;
      };
    };

    distrobox = {
      enable = true;
      containers = {
        common-debian = {
          image = "debian:13";
          additional_packages = "git";
          entry = true;
          init_hooks = [
            "ln -sf /usr/bin/distrobox-host-exec /usr/local/bin/docker"
            "ln -sf /usr/bin/distrobox-host-exec /usr/local/bin/docker-compose"
          ];
        };
        random-things = {
          clone = "common-debian";
          entry = false;
        };
      };
    };

    # neovide 0.17.0-0.17.6 attach with ext_messages while init runs, which
    # makes noice raise an error that pops up on every start
    neovide = {
      enable = true;
      settings.startup-message-capture = false;
    };

    # activation writes the stylix theme and fonts into settings.json and
    # leaves the rest of it, and the extensions installed by hand, alone
    vscodium = {
      enable = true;
      profiles.default.mutableUserSettings = true;
    };

    lf.enable = true;
    ranger = {
      enable = true;
      # it is ranger-fm on pypi, which nixpkgs' new name check trips over.
      # nixpkgs master skips the check too
      package = pkgs.ranger.overridePythonAttrs { dontCheckPythonMetadata = true; };
    };
    xplr.enable = true;
    zathura = {
      enable = true;
      options = {
        selection-clipboard = "clipboard";
      };
    };
  };

  services.kdeconnect.enable = true;

  # with the smb shares mounts.nix adds
  gtk.gtk3.bookmarks = map (dir: "file://${config.home.homeDirectory}/${dir} ${dir}") [
    "Downloads"
    "Pictures"
  ];

  xdg = {
    mimeApps = {
      enable = true;
      defaultApplications = {
        "application/pdf" = "org.pwmt.zathura.desktop";
        "image/png" = "feh.desktop";
        "inode/directory" = "yazi-folder.desktop";
      };
    };

    desktopEntries = {
      yazi-folder = {
        name = "Files";
        genericName = "File Manager";
        exec = "${open-tui}/bin/open-tui yazi %F";
        icon = "system-file-manager";
        terminal = false;
        type = "Application";
        categories = [
          "System"
          "FileTools"
          "FileManager"
        ];
        mimeType = [ "inode/directory" ];
        startupNotify = true;
      };

      systemctl-tui = inTerminal "Systemctl TUI" "systemctl-tui";
      systemctl-tui-sudo = inTerminal "Systemctl TUI (sudo)" ''bash -c "sudo systemctl-tui"'';
    };
  };

  home.packages = with pkgs; [
    # keep-sorted start
    (tesseract.override { enableLanguages = [ "eng" ]; })
    cage
    comic-mandown
    dejsonlz4
    freerdp
    gnome-clocks
    gram
    ncdu
    nix-search-cli
    obsidian
    onlyoffice-desktopeditors
    pandoc
    proselint
    pscircle
    qbittorrent-enhanced-nox
    raddebugger
    remmina
    rnote
    signal-desktop
    silicon
    sqlite
    statix
    typst
    vimb
    webex
    xdg-utils
    zoom-us
    zulip
    # keep-sorted end
  ];
}
