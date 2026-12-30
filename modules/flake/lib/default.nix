{ lib, inputs }:

lib.fixedPoints.makeExtensible (_: {
  # base00 to base0F
  base16Names = map (n: "base0${lib.strings.toUpper (lib.trivial.toHexString n)}") (
    lib.lists.range 0 15
  );

  mkHost = import ./mkhost.nix { inherit lib inputs; };
})
