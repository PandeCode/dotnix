{
  imports = [
    ../../modules/home

    # keep-sorted start
    ./app-themes.nix
    ./apps.nix
    ./browsers.nix
    ./desktop.nix
    ./files.nix
    ./gaming.nix
    ./git.nix
    ./i3.nix
    ./mail.nix
    ./media.nix
    ./modes.nix
    ./navidrome.nix
    ./niri.nix
    ./shell.nix
    ./theme.nix
    ./tools.nix
    ./wayland.nix
    ./wm.nix
    ./x11.nix
    # keep-sorted end
  ];

  # the release this home was first set up with, not the current one
  home.stateVersion = "24.11";
}
