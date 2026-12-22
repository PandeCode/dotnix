# subsonic music player for the terminal, not in nixpkgs
{
  lib,
  buildGoModule,
  fetchFromGitHub,
  makeWrapper,
  mpv,
}:

buildGoModule (finalAttrs: {
  pname = "subtui";
  version = "2.15.0";

  src = fetchFromGitHub {
    owner = "MattiaPun";
    repo = "SubTUI";
    tag = "v${finalAttrs.version}";
    hash = "sha256-nTu8ucld8rDa3WP4eqkkOe3diNzs7MY90QRKl3Kmm0E=";
  };

  vendorHash = "sha256-XtTO9muHlPJu+BHk2+bt7M4tCNGud52cjAswCFpjv2w=";
  proxyVendor = true;

  ldflags = [
    "-s"
    "-w"
    "-X main.version=${finalAttrs.version}"
  ];

  nativeBuildInputs = [ makeWrapper ];

  # a plain mpv first: mine loads the mpris script, and the media keys would
  # see two players
  postInstall = ''
    mv $out/bin/SubTUI $out/bin/subtui
    wrapProgram $out/bin/subtui --prefix PATH : ${lib.strings.makeBinPath [ mpv ]}
  '';

  meta = {
    description = "Subsonic music player for the terminal";
    homepage = "https://github.com/MattiaPun/SubTUI";
    license = lib.licenses.mit;
    mainProgram = "subtui";
    platforms = lib.platforms.linux;
  };
})
