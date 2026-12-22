# players for music.<domain>, signed in from the first start. caddy tells
# navidrome who you are from the tailscale device and navidrome then skips
# the password, but both players want one filled in, so it is a placeholder
{
  config,
  lib,
  osConfig,
  pkgs,
  self,
  ...
}:

let
  inherit (self.packages.${pkgs.stdenv.hostPlatform.system}) subtui;

  url = "https://music.${osConfig.dotnix.home.domain}";
  user = config.home.username;
  password = "tailscale";

  toml = pkgs.formats.toml { };

  # any fixed id, it ties the server to its password in the keyring
  id = "b6f0c1de-5a0b-4c53-9d53-0e6f3c1f7a52";

  supersonicConfig = toml.generate "supersonic.toml" {
    Application.EnableAutoUpdateChecker = false;
    Servers = [
      {
        ServerType = "Subsonic";
        Hostname = url;
        Username = user;
        ID = id;
        Nickname = "Navidrome";
        Default = true;
      }
    ];
  };

  subtuiLogin = toml.generate "subtui-credentials.toml" {
    server = {
      inherit url password;
      auth_method = "plaintext";
      username = user;
    };
    security.redact_credentials_in_logs = true;
  };

  # supersonic only reads its password from the keyring. without a keyring it
  # still starts and asks
  supersonic = pkgs.symlinkJoin {
    name = "supersonic";
    paths = [ pkgs.supersonic ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/supersonic --run ${lib.strings.escapeShellArg ''
        secret() { ${lib.meta.getExe' pkgs.libsecret "secret-tool"} "$@" service supersonic username ${id}; }
        secret lookup >/dev/null || printf %s ${password} | secret store --label "Supersonic, ${url}" || true
      ''}
    '';
  };
in

lib.modules.mkIf (osConfig.dotnix.profiles.apps.enable && osConfig.dotnix.home.ca != null) {
  home.packages = [
    subtui
    supersonic
  ];

  # copied once, not linked: both players write to these files
  home.activation.navidromePlayers = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    seed() {
      [ -e "$2" ] || run install -Dm600 "$1" "$2"
    }
    seed ${supersonicConfig} ${lib.strings.escapeShellArg config.xdg.configHome}/supersonic/config.toml
    seed ${subtuiLogin} "$HOME/.config/subtui/credentials.toml"
  '';
}
