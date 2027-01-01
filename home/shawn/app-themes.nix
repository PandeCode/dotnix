# ~/.config/stylix/imgui, dvui and page.css: the palettes for programs and
# pages of mine, next to the palette.sh, scss and lua from theme.nix. dark and
# light both go in, so a program can switch while it runs
{ lib, osConfig, ... }:

let
  inherit (osConfig.dotnix.profiles) theme;

  palettes = {
    dark = theme.palette;
    inherit (theme.palettes) light;
  };
  roles = lib.attrsets.attrNames palettes.dark;

  # error is a keyword in zig and operator one in c++
  field =
    role:
    {
      error = "err";
      operator = "op";
    }
    .${role} or role;

  # the channels of "#rrggbb" as numbers
  channels =
    color:
    map (at: toString (lib.trivial.fromHexString (lib.strings.substring at 2 color))) [
      1
      3
      5
    ];

  # not a hex number, so a bgra build of imgui stays right
  imguiColor = color: "IM_COL32(${lib.strings.concatStringsSep ", " (channels color)}, 255)";

  # not fromHex, which runs into the comptime branch quota
  dvuiColor =
    color:
    let
      channel = lib.lists.elemAt (channels color);
    in
    ".{ .r = ${channel 0}, .g = ${channel 1}, .b = ${channel 2} }";

  # one line per role
  each = line: lib.strings.concatMapStrings (role: "${line role}\n") roles;
  fields = color: palette: each (role: "    .${field role} = ${color palette.${role}},");

  # the public page's names, for the roles it calls something else
  pageNames = {
    surface = "panel";
    border = "line";
  };
  # the ones it has no use for
  pageRoles = lib.lists.subtractLists [
    "raised"
    "dim"
    "soft"
    "embedded"
  ] roles;
  pageColors =
    indent: palette:
    lib.strings.concatMapStrings (
      role: "${indent}--${pageNames.${role} or role}: ${palette.${role}};\n"
    ) pageRoles;
in

lib.modules.mkIf theme.enable {
  xdg.configFile = {
    "stylix/imgui/theme.hpp".source = ../../config/stylix/theme.hpp;
    "stylix/imgui/palette.hpp".text = ''
      // the palette from dotnix, by role
      #pragma once

      #include "imgui.h"

      struct Palette {
      ${each (role: "    ImU32 ${field role};")}};

      inline constexpr Palette palette_dark = {
      ${fields imguiColor palettes.dark}};

      inline constexpr Palette palette_light = {
      ${fields imguiColor palettes.light}};
    '';

    "stylix/dvui/theme.zig".source = ../../config/stylix/theme.zig;
    "stylix/dvui/Palette.zig".text = ''
      //! the palette from dotnix, by role

      const Color = @import("dvui").Color;

      const Palette = @This();

      ${each (role: "${field role}: Color,")}
      pub const dark: Palette = .{
      ${fields dvuiColor palettes.dark}};

      pub const light: Palette = .{
      ${fields dvuiColor palettes.light}};
    '';

    # style.css of the public page
    "stylix/page.css".text = ''
      /* the palette from dotnix */
      :root {
          color-scheme: dark;
      ${pageColors "    " palettes.dark}
          /* the names the subsites used before, shaderbattle's style.css reads them */
          --fg: var(--text);
          --link: var(--accent);
          --mono-bg: var(--panel);

          --sans: Lexend, system-ui, sans-serif;
          --mono: "Fantasque Sans Mono", ui-monospace, monospace;
      }

      @media (prefers-color-scheme: light) {
          :root {
              color-scheme: light;
      ${pageColors "        " palettes.light}    }
      }

    ''
    + builtins.readFile ../../config/stylix/page.css;
  };
}
