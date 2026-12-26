# what firefly serves; its address and passwords are private
{ config, lib, ... }:

let
  feeds = import ../../home/shawn/feeds.nix;
in

{
  dotnix = {
    services = {
      agda.enable = true;
      atuin.enable = true;
      beszel.enable = true;
      books.enable = true;
      builder.enable = true;
      cache = {
        enable = true;
        # what the build workflow builds comes here
        upload = true;
      };
      code.enable = true;
      compute.enable = true;
      config.enable = true;
      dashboard = {
        enable = true;
        feeds = map (feed: feed.url) feeds;
        # the README's new machine commands, to copy from any device
        copy =
          lib.attrsets.mapAttrs
            (_: text: {
              group = "Commands";
              inherit text;
            })
            {
              "Install Nix" = "curl -sSf -L https://install.lix.systems/lix | sh -s -- install";
              "Try my editor" =
                "nix run github:pandecode/hermes --extra-experimental-features 'nix-command flakes' --accept-flake-config";
              "Try my scripts" =
                "nix shell github:pandecode/dotnix#scripts --extra-experimental-features 'nix-command flakes'";
              "Get my tmux config" =
                "curl -fsSL https://raw.githubusercontent.com/pandecode/dotnix/main/config/tmux/.tmux.conf -o ~/.tmux.conf";
              "Join the tailnet" = "curl -fsSL https://tailscale.com/install.sh | sh && sudo tailscale up";
              "Trust the home CA on debian or ubuntu" =
                "curl -fsSL https://raw.githubusercontent.com/pandecode/dotnix/main/keys/home-ca.crt | sudo tee /usr/local/share/ca-certificates/home-ca.crt >/dev/null && sudo update-ca-certificates";
              "Trust the home CA on fedora or arch" =
                "curl -fsSL https://raw.githubusercontent.com/pandecode/dotnix/main/keys/home-ca.crt -o /tmp/home-ca.crt && sudo trust anchor --store /tmp/home-ca.crt";
            };
      };
      dav.enable = true;
      files.enable = true;
      firefox.enable = true;
      forgejo = {
        enable = true;
        runner = true;
      };
      manga.enable = true;
      money.enable = true;
      navidrome.enable = true;
      news = {
        enable = true;
        inherit feeds;
      };
      novels.enable = true;
      ntfy.enable = true;
      office.enable = true;
      papers.enable = true;
      pdf.enable = true;
      photos.enable = true;
      read.enable = true;
      # the i3 session, to pick up where you left off from kazuha
      screen = {
        enable = true;
        login = true;
      };
      search.enable = true;
      term.enable = true;

      # always on, so the vault syncs even when kazuha and the phone are never
      # online together. it lives in the shared folder, so files.<domain> shows it
      syncthing = {
        enable = true;
        folders.main = "${config.dotnix.services.files.folder}/vaults/main";
      };
    };

    # on the data drive, so a dead root drive leaves them; a copy on another
    # machine is still to come
    backup.repository = "/srv/backup";
  };
}
