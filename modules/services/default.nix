# services firefly runs for the other machines; each is off until enabled
{ config, lib, ... }:

{
  imports = [
    # keep-sorted start
    ./agda.nix
    ./atuin.nix
    ./backup.nix
    ./beszel.nix
    ./books.nix
    ./builder.nix
    ./cache.nix
    ./code.nix
    ./compute.nix
    ./config.nix
    ./dashboard.nix
    ./dav.nix
    ./files.nix
    ./firefox.nix
    ./forgejo.nix
    ./home.nix
    ./manga.nix
    ./money.nix
    ./navidrome.nix
    ./news.nix
    ./notify.nix
    ./novels.nix
    ./ntfy.nix
    ./office.nix
    ./papers.nix
    ./pdf.nix
    ./photos.nix
    ./read.nix
    ./sandbox.nix
    ./screen.nix
    ./search.nix
    ./syncthing.nix
    ./term.nix
    ./theme.nix
    # keep-sorted end
  ];

  # the ones that need a password skip themselves without it; say so
  warnings =
    lib.attrsets.mapAttrsToList
      (
        name: _:
        "dotnix.services.${name} is enabled without a passwordFile, so what needs the password is skipped"
      )
      (
        lib.attrsets.filterAttrs (
          _: s: s.enable or false && s ? passwordFile && s.passwordFile == null
        ) config.dotnix.services
      )
    ++ lib.lists.optional (
      config.dotnix.backup.enable && config.dotnix.backup.passwordFile == null
    ) "dotnix.backup is enabled without a passwordFile, so there are no backups";
}
