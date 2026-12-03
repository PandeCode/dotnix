# koreader with my paperless plugin, trusting the system's certificates, so
# the home CA too. koreader-to-kobo copies the plugin, a patch that keeps
# the home CA in the kobo's own bundle, and the CA itself onto a kobo
{
  lib,
  koreader,
  luajit,
}:

let
  ca = ../../keys/home-ca.crt;
in

koreader.overrideAttrs (old: {
  postInstall = (old.postInstall or "") + ''
    cp -r ${./paperless.koplugin} $out/lib/koreader/plugins/paperless.koplugin

    # luasec reads koreader's own bundle before the system's
    ln -sf /etc/ssl/certs/ca-certificates.crt $out/lib/koreader/data/ca-bundle.crt

    kobo=$out/share/kobo
    mkdir -p $kobo/plugins $kobo/patches
    cp -r ${./paperless.koplugin} $kobo/plugins/paperless.koplugin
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
