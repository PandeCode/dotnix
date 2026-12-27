{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  c = config.lib.stylix.colors.withHashtag;
  theme = osConfig.dotnix.profiles.theme;
  p = config.dotnix.theme.palette;

  bases = map (n: "base0${lib.strings.toUpper (lib.trivial.toHexString n)}") (lib.lists.range 0 15);
  colors = map (name: c.${name}) bases;

  # gf2 wants bare hex
  s = config.lib.stylix.colors;
  gf2Theme = pkgs.writeText "gf2-theme.ini" (
    lib.generators.toINI { } {
      theme = {
        panel1 = s.base01;
        panel2 = s.base00;
        text = s.base05;
        textDisabled = lib.strings.removePrefix "#" p.dim;
        border = lib.strings.removePrefix "#" p.border;
        buttonNormal = s.base02;
        buttonHovered = s.base03;
        buttonPressed = s.base00;
        buttonDisabled = s.base01;
        textboxNormal = s.base02;
        textboxFocused = s.base03;
        codeFocused = s.base02;
        codeBackground = s.base00;
        codeDefault = s.base05;
        codeComment = lib.strings.removePrefix "#" p.muted;
        codeString = s.base0B;
        codeNumber = s.base09;
        codeOperator = s.base0C;
        codePreprocessor = s.base0E;
        selected = lib.strings.removePrefix "#" p.accent;
        textSelected = s.base00;
        # the status light, accent1 while running and accent2 when stopped
        accent1 = s.base08;
        accent2 = s.base0B;
      };
    }
    # blank line before whatever section comes next
    + "\n"
  );

  # gf2 writes trusted_folders into its config, so it can't be a store link.
  # swap in the theme section and leave the rest alone
  setGf2Theme = pkgs.writeShellScript "set-gf2-theme" ''
    ini=$HOME/.config/gf2_config.ini
    touch "$ini"
    {
      cat ${gf2Theme}
      ${lib.meta.getExe pkgs.gawk} '/^\[/ { skip = ($0 == "[theme]") } !skip' "$ini"
    } > "$ini.tmp"
    mv "$ini.tmp" "$ini"
  '';

  # config/tmux/.tmux.conf keeps these in place of its own when @theme is set
  tmuxColors = {
    inherit (p)
      bg
      surface
      muted
      text
      bright
      warn
      error
      ;
    line = p.border;
    normal = p.accent;
    insert = p.string;
    visual = p.keyword;
    command = p.type;
    replace = p.error;
  };

  # librewolf's own names for its colors, from
  # chrome://global/skin/design-system/tokens-shared.css
  librewolfColors = lib.strings.concatLines (
    lib.attrsets.mapAttrsToList (token: color: "--${token}: ${color} !important;") {
      # tab strip
      toolbox-background-color = p.surface;
      toolbox-background-color-inactive = p.surface;
      toolbox-text-color = p.text;
      toolbox-text-color-inactive = p.muted;
      tab-background-color-hover = p.raised;
      tab-background-color-selected = p.bg;
      tab-text-color-selected = p.bright;

      # address bar and the buttons around it
      toolbar-background-color = p.bg;
      toolbar-text-color = p.text;
      toolbar-field-background-color = p.surface;
      toolbar-field-background-color-focus = p.surface;
      toolbar-field-border-color = p.border;
      toolbar-field-border-color-focus = p.accent;
      toolbar-field-text-color = p.text;
      toolbar-field-text-color-focus = p.bright;
      toolbarbutton-icon-fill = p.text;
      toolbarbutton-icon-fill-attention = p.accent;
      urlbar-box-background-color = p.raised;
      urlbarview-background-color-hover = p.raised;
      urlbarview-background-color-selected = p.raised;
      urlbarview-text-color-selected = p.bright;

      # menus and the sidebar
      panel-background-color = p.surface;
      panel-text-color = p.text;
      panel-border-color = p.border;
      panel-separator-color = p.border;
      sidebar-background-color = p.surface;
      sidebar-text-color = p.text;
      sidebar-border-color = p.border;
      chrome-content-separator-color = p.border;

      # settings, the new tab page and dialogs
      background-color-canvas = p.bg;
      background-color-box = p.surface;
      text-color = p.text;
      text-color-deemphasized = p.muted;
      border-color = p.border;
      color-accent-primary = p.accent;
      color-accent-primary-hover = p.accent;
      color-accent-primary-active = p.accent;
      color-accent-primary-selected = p.accent;
      button-background-color = p.raised;
      button-background-color-hover = p.border;
      button-background-color-active = p.border;
      button-text-color = p.text;
      button-text-color-primary = p.bg;
      input-background-color = p.surface;
      input-text-color = p.text;

      # everything else rounds by these
      border-radius-xsmall = "0";
      border-radius-small = "0";
      border-radius-medium = "0";
      border-radius-large = "0";
      border-radius-xlarge = "0";
    }
    ++ [ "color-scheme: ${config.stylix.polarity} !important;" ]
  );

  # one section per polarity: fish picks by the terminal's background, also in
  # shells already open when it changes
  fishTheme =
    let
      section =
        name: palette:
        let
          r = lib.attrsets.mapAttrs (_: lib.strings.removePrefix "#") palette;
        in
        ''
          [${name}]
          fish_color_normal --reset
          fish_color_command ${r.func}
          fish_color_keyword ${r.keyword}
          fish_color_param ${r.text}
          fish_color_option ${r.property}
          fish_color_quote ${r.string}
          fish_color_escape ${r.number}
          fish_color_operator ${r.operator}
          fish_color_redirection ${r.operator}
          fish_color_end ${r.operator}
          fish_color_error ${r.error}
          fish_color_comment ${r.muted}
          fish_color_autosuggestion ${r.muted}
          fish_color_valid_path --underline
          fish_color_match --background=${r.raised}
          fish_color_search_match --background=${r.raised}
          fish_color_selection --background=${r.raised}
          fish_color_history_current --bold
          fish_color_cancel --reverse
          fish_color_cwd ${r.func}
          fish_color_cwd_root ${r.error}
          fish_color_user ${r.ok}
          fish_color_host --reset
          fish_color_host_remote ${r.warn}
          fish_color_status ${r.error}
          fish_pager_color_completion ${r.text}
          fish_pager_color_description ${r.muted}
          fish_pager_color_prefix ${r.bright} --bold
          fish_pager_color_progress ${r.muted}
          fish_pager_color_selected_background --background=${r.raised}
          fish_pager_color_selected_completion ${r.bright}
          fish_pager_color_selected_description ${r.text}
          fish_pager_color_selected_prefix ${r.bright} --bold
        '';
    in
    lib.strings.concatStringsSep "\n" [
      (section "dark" theme.palette)
      (section "light" theme.palettes.light)
      # terminals that don't tell
      (section "unknown" p)
    ];

  fzfColors = lib.strings.concatStringsSep "," (
    [ config.stylix.polarity ]
    ++ lib.attrsets.mapAttrsToList (part: color: "${part}:${color}") {
      inherit (p) bg border;
      fg = p.text;
      "bg+" = p.raised;
      "fg+" = p.bright;
      gutter = p.bg;
      hl = p.type;
      "hl+" = p.type;
      query = p.bright;
      pointer = p.accent;
      marker = p.accent;
      prompt = p.accent;
      info = p.muted;
      header = p.muted;
      label = p.muted;
      spinner = p.muted;
      separator = p.border;
      scrollbar = p.dim;
    }
  );

  mono = config.stylix.fonts.monospace.name;

  # programs that read their files again on SIGUSR2. the name is a regex for
  # the whole process name, which the kernel cuts at 15 characters
  reload = name: "${lib.meta.getExe' pkgs.procps "pkill"} -u $USER -USR2 -x '${name}' || true";
  reloadGhostty = reload "(\\.ghostty-wrappe|ghostty)";
  reloadBtop = reload "btop";
  reloadWaybar = "${lib.meta.getExe' pkgs.procps "pkill"} -u $USER -USR2 waybar || true";

  windowColors = {
    active-color = p.accent;
    inactive-color = p.dim;
    urgent-color = p.error;
  };

  # the roles for scripts, prefixed so sourcing them clobbers nothing
  roles = lib.attrsets.attrNames p;
in

lib.modules.mkIf theme.enable {
  stylix = {
    enable = true;
    polarity = "dark";
    icons = {
      enable = true;
      package = pkgs.papirus-icon-theme;
      dark = "Papirus-Dark";
      light = "Papirus-Light";
    };

    targets = {
      # themed by hand
      rofi.enable = false;
      neovim.enable = false;
      waybar.enable = false;
      swaync.enable = false;
      fzf.enable = false;
      # sets the terminal's colors from every shell, over its own theme
      fish.enable = false;

      # stylix uses the function blue for the accent and mauve for warnings
      gtk.extraCss = ''
        @define-color accent_color ${p.accent};
        @define-color accent_bg_color ${p.accent};
        @define-color warning_color ${p.warn};
        @define-color warning_bg_color ${p.warn};
        /* gtk4 without libadwaita. gtk3 skips it with a warning */
        :root {
          --accent-bg-color: ${p.accent};
          --accent-color: ${p.accent};
          --warning-color: ${p.warn};
        }

        * { border-radius: 0; }
        /* round is what tells them from checkboxes */
        radio { border-radius: 100%; }
      '';

      # kvantum's focus and selection
      qt.colors.override = {
        base0D-hex = lib.strings.removePrefix "#" p.accent;
        base0E-hex = lib.strings.removePrefix "#" p.accent;
      };

      librewolf.profileNames = [ "main" ];
    };
  };

  home.activation.gf2Theme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${setGf2Theme}
  '';

  home.file.".tmux.conf" = {
    # ahead of the source line in shell.nix
    text = lib.modules.mkBefore (
      lib.strings.concatLines (
        [ "set -g @theme stylix" ]
        ++ lib.attrsets.mapAttrsToList (role: color: ''set -g @c_${role} "${color}"'') tmuxColors
      )
    );
    onChange = "${lib.meta.getExe pkgs.tmux} source-file ~/.tmux.conf >/dev/null 2>&1 || true";
  };

  programs.fish.interactiveShellInit = "fish_config theme choose dotnix";

  # a file, so shells that are already open get the new colors too
  home.sessionVariables.FZF_DEFAULT_OPTS_FILE = "${config.xdg.configHome}/fzf/colors";

  programs.librewolf.profiles.main = {
    settings."toolkit.legacyUserProfileCustomizations.stylesheets" = true;
    userChrome = ":root {\n${librewolfColors}}\n";
    # not about:blank, sites use it for empty frames
    userContent = ''
      @-moz-document regexp("about:(?!blank|srcdoc).*") {
      :root {
      ${librewolfColors}}
      }
    '';
  };

  # one string, so a mode that changes a color or the font restarts swaync
  services.swaync.style = ''
    :root {
    ${lib.strings.concatLines (map (role: "  --palette-${role}: ${p.${role}};") roles)}
      --font: "${config.stylix.fonts.sansSerif.name}";
      --font-size: ${toString config.stylix.fonts.sizes.popups}pt;
    }

  ''
  + builtins.readFile ../../config/swaync/style.css;

  # stylix sets sxiv's names, nsxiv has its own. the foreground is the frame
  # of the selected thumbnail
  xresources.properties = {
    "Nsxiv.window.background" = p.bg;
    "Nsxiv.window.foreground" = p.accent;
    "Nsxiv.mark.foreground" = p.warn;
    "Nsxiv.bar.background" = p.surface;
    "Nsxiv.bar.foreground" = p.text;
    "Nsxiv.bar.font" =
      "${config.stylix.fonts.sansSerif.name}-${toString config.stylix.fonts.sizes.applications}";
  };

  # stylix has the function blue here
  programs.lazygit.settings.gui.theme.activeBorderColor = lib.modules.mkForce [
    p.accent
    "bold"
  ];

  xdg.configFile = {
    "gowall/config.yml" = {
      text = builtins.toJSON {
        EnableImagePreviewing = false;
        themes = [
          {
            name = "nix";
            inherit colors;
          }
        ];
      };
      # in the background, recoloring takes a few seconds. activation has its
      # own short PATH
      onChange = ''
        if [[ -n ''${WAYLAND_DISPLAY:-} ]]; then
          SILENT=1 PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin:$PATH \
            ${lib.meta.getExe' pkgs.util-linux "setsid"} -f wall backdrop </dev/null >/dev/null 2>&1 || true
        fi
      '';
    };

    "fish/themes/dotnix.theme".text = fishTheme;
    "fzf/colors".text = "--color=${fzfColors}\n";

    "ghostty/config" = lib.modules.mkIf config.programs.ghostty.enable { onChange = reloadGhostty; };
    "ghostty/themes/stylix" = lib.modules.mkIf config.programs.ghostty.enable {
      onChange = reloadGhostty;
    };
    "btop/themes/stylix.theme".onChange = reloadBtop;

    "stylix/font".text = config.stylix.fonts.sansSerif.name;
    "stylix/font-size".text = toString config.stylix.fonts.sizes.applications;
    "stylix/icon-theme".text = config.gtk.iconTheme.name;

    "stylix/style.sh".text = lib.strings.concatLines (map (name: "export ${name}=${c.${name}}") bases);

    "stylix/style.scss".text = lib.strings.concatLines (map (name: "\$${name}: ${c.${name}};") bases);

    "stylix/style.lua".text = ''
      return {
      ${lib.strings.concatLines (map (name: "  ${name} = '${c.${name}}',") bases)}}
    '';

    "stylix/palette.sh".text = lib.strings.concatLines (
      map (role: "export palette_${role}=${p.${role}}") roles
    );

    "stylix/palette.scss".text = lib.strings.concatLines (
      map (role: "\$palette-${role}: ${p.${role}};") roles
    );

    "stylix/palette.lua".text = ''
      return {
      ${lib.strings.concatLines (map (role: "  ${role} = '${p.${role}}',") roles)}}
    '';

    # config/waybar/style.css imports these two. a mode changes only them of
    # waybar's files, so they are the ones that have to tell waybar to reload
    "waybar/palette.css" = lib.modules.mkIf config.programs.waybar.enable {
      text = lib.strings.concatLines (map (role: "@define-color ${role} ${p.${role}};") roles);
      onChange = reloadWaybar;
    };

    # the mono font shrinks the nixos logo to one cell, propo draws it as big
    # as the text
    "waybar/font.css" = lib.modules.mkIf config.programs.waybar.enable {
      text = ''
        * {
          font-family: "${mono}", monospace;
          font-size: ${toString (config.stylix.fonts.sizes.desktop * 4 / 3)}px;
        }

        #custom-nixos {
          font-family: "${lib.strings.replaceStrings [ "Font Mono" ] [ "Font Propo" ] mono}", monospace;
        }
      '';
      onChange = reloadWaybar;
    };
  };

  # the password prompt
  xdg.configFile."hypr/hyprtoolkit.conf" = lib.modules.mkIf osConfig.dotnix.wayland.enable {
    text =
      let
        rgb = color: "rgb(${lib.strings.removePrefix "#" color})";
        size = config.stylix.fonts.sizes.popups;
      in
      lib.generators.toKeyValue { } {
        background = rgb p.bg;
        base = rgb p.surface;
        # borders and the details box, which has dimmed text on it
        alternate_base = rgb p.raised;
        text = rgb p.text;
        # only drawn on the accent
        bright_text = rgb p.bg;
        link_text = rgb p.accent;
        accent = rgb p.accent;
        accent_secondary = rgb p.accent;
        rounding_large = 0;
        rounding_small = 0;

        font_family = config.stylix.fonts.sansSerif.name;
        font_family_monospace = mono;
        font_size = size;
        small_font_size = size - 1;
        h1_size = size + 8;
        h2_size = size + 4;
        h3_size = size + 2;
        icon_theme = config.gtk.iconTheme.name;
      };
  };

  # the x11 popups, picked by name in modules/profiles/desktop.nix. gtk draws
  # what is left out here from its own theme
  xdg.dataFile."themes/dotnix/xfce-notify-4.0/gtk.css" = lib.modules.mkIf osConfig.dotnix.x11.enable {
    text = ''
      #XfceNotifyWindow {
        background: ${p.surface};
        border: 1px solid ${p.dim};
        border-radius: 0;
        font-family: "${config.stylix.fonts.sansSerif.name}";
        font-size: ${toString config.stylix.fonts.sizes.popups}pt;
      }
      #XfceNotifyWindow label, #XfceNotifyWindow image { color: ${p.text}; }
      /* a running daemon keeps the icon theme it started with */
      #XfceNotifyWindow image { -gtk-icon-theme: "${config.gtk.iconTheme.name}"; }
      #XfceNotifyWindow label#summary { color: ${p.bright}; font-weight: bold; }
      #XfceNotifyWindow label link { color: ${p.accent}; }
      #XfceNotifyWindow button {
        background: ${p.raised};
        border: 1px solid ${p.border};
        border-radius: 0;
        box-shadow: none;
        text-shadow: none;
      }
      #XfceNotifyWindow button:hover { border-color: ${p.accent}; }
      #XfceNotifyWindow progressbar { margin-top: 6px; }
      #XfceNotifyWindow progressbar trough {
        background: ${p.raised};
        border: none;
        border-radius: 0;
        min-height: 6px;
      }
      #XfceNotifyWindow progressbar progress {
        background: ${p.info};
        border: none;
        border-radius: 0;
        min-height: 6px;
      }
    '';
    # the daemon reads the css again only when the theme setting changes, so
    # set it to nothing and back
    onChange = ''
      (
        : "''${DBUS_SESSION_BUS_ADDRESS:=unix:path=/run/user/$(id -u)/bus}"
        export DBUS_SESSION_BUS_ADDRESS
        theme() { ${lib.meta.getExe' pkgs.xfconf "xfconf-query"} -c xfce4-notifyd -p /theme "$@"; }
        ${lib.meta.getExe' pkgs.procps "pgrep"} -u $USER -x xfce4-notifyd >/dev/null &&
          old=$(theme) && theme -s "" && theme -s "$old"
      ) || true
    '';
  };

  # stylix has no niri target (that came from niri-flake)
  dotnix.niri.settings = {
    layout = {
      # behind the windows until awww has drawn the wallpaper
      background-color = p.bg;
      # tabs take their colors from the border
      focus-ring = windowColors;
      border = windowColors;
      insert-hint.color = "${p.accent}80";
    };

    overview.backdrop-color = p.bg;

    recent-windows.highlight = {
      active-color = p.accent;
      urgent-color = p.error;
    };
  };
}
