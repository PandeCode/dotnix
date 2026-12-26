# koreader with my paperless plugin and the suwayomi one, trusting the
# system's certificates, so the home CA too. koreader-to-kobo copies the
# plugins, a patch that keeps the home CA in the kobo's own bundle, and the
# CA itself onto a kobo
{
  lib,
  koreader,
  luajit,
  # from nixbuilds, so only there when that overlay is
  suwayomi-koplugin ? null,
}:

let
  ca = ../../keys/home-ca.crt;
in

koreader.overrideAttrs (old: {
  postInstall = (old.postInstall or "") + ''
    plugins=$out/lib/koreader/plugins
    kobo=$out/share/kobo
    mkdir -p $kobo/plugins $kobo/patches

    cp -r ${./paperless.koplugin} $plugins/paperless.koplugin
    cp -r ${./paperless.koplugin} $kobo/plugins/paperless.koplugin
    ${lib.strings.optionalString (suwayomi-koplugin != null) ''
      cp -r --no-preserve=mode ${suwayomi-koplugin}/suwayomi.koplugin $plugins
      # the server it starts out with, which its settings can change
      substituteInPlace $plugins/suwayomi.koplugin/suwayomi/settings.lua \
        --replace-fail 'server_url = ""' 'server_url = "https://manga.home.arpa"'
      cp -r $plugins/suwayomi.koplugin $kobo/plugins
    ''}

    # luasec reads koreader's own bundle before the system's
    ln -sf /etc/ssl/certs/ca-certificates.crt $out/lib/koreader/data/ca-bundle.crt

    cp ${./patches/1-trust-certs.lua} $kobo/patches/1-trust-certs.lua
    ${lib.strings.optionalString (builtins.pathExists ca) ''
      install -Dm644 ${ca} $kobo/certs/home-ca.crt
    ''}
    install -Dm755 ${./to-kobo.sh} $out/bin/koreader-to-kobo
    substituteInPlace $out/bin/koreader-to-kobo --subst-var kobo
    patchShebangs $out/bin/koreader-to-kobo
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [
    (luajit.withPackages (p: [
      p.luasocket
      p.rapidjson
    ]))
  ];
  installCheckPhase = ''
    runHook preInstallCheck
    (cd ${./.} && luajit test/client_test.lua)
    runHook postInstallCheck
  '';
})
