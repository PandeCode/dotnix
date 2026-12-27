# the palette of the running polarity, for programs themed by hand. a mode
# that turns stylix light (daylight) takes them with it
{
  config,
  lib,
  osConfig,
  ...
}:

let
  inherit (osConfig.dotnix.profiles) theme;
in

{
  options.dotnix.theme.palette = lib.options.mkOption {
    type = lib.types.attrsOf lib.types.str;
    readOnly = true;
    default = if config.stylix.polarity == "light" then theme.palettes.light else theme.palette;
    defaultText = lib.options.literalMD "the dark or light palette, by stylix's polarity";
    description = "The colors in use, by role.";
  };
}
