{
  inputs,
  lib,
  osConfig,
  pkgs,
  ...
}:

let
  spicePkgs = inputs.spicetify-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system};
in

{
  imports = [ inputs.spicetify-nix.homeManagerModules.spicetify ];

  config = lib.modules.mkIf osConfig.dotnix.profiles.apps.enable {
    programs = {
      mpv = {
        enable = true;
        scripts = with pkgs.mpvScripts; [
          autosub
          memo
          mpris
          uosc
        ];
        extraInput = ''
          esc quit #! Quit
        '';
        # blu-ray playback
        extraMakeWrapperArgs = [
          "--prefix"
          "LD_LIBRARY_PATH"
          ":"
          (lib.strings.makeLibraryPath [
            pkgs.libaacs
            pkgs.libbluray
          ])
        ];
      };

      spicetify = {
        enable = true;
        enabledCustomApps = with spicePkgs.apps; [
          lyricsPlus
          marketplace
          ncsVisualizer
          newReleases
          {
            name = "eternal-jukebox";
            src = pkgs.fetchFromGitHub {
              owner = "Pithaya";
              repo = "spicetify-apps-dist";
              rev = "ab6d4440bcbf0ad0060c5a19581b43605720f113";
              hash = "sha256-4P8wHBvjzjRvzhBTU8zVD+2QCZAw5A9BgmYiG59UcQA=";
            };
          }
        ];
        enabledExtensions = with spicePkgs.extensions; [
          adblock
          hidePodcasts
          # shuffle+
          shuffle
        ];
      };
    };

    home.packages = with pkgs; [
      anime4k
      pqiv
      spotifast
      vlc
    ];
  };
}
