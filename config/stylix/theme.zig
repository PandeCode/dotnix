//! maps the palette onto a dvui theme: square corners, the accent for focus
//! and selected things, app1 to app3 for ok, warn and info.
//!
//!     dvui.themeSet(theme.dark(fonts));

const dvui = @import("dvui");
const Palette = @import("Palette.zig");

pub const Fonts = struct {
    body: dvui.Font,
    mono: dvui.Font,
    sources: []const dvui.Font.Source,
};

pub fn dark(fonts: Fonts) dvui.Theme {
    return from("dotnix dark", true, .dark, fonts);
}

pub fn light(fonts: Fonts) dvui.Theme {
    return from("dotnix light", false, .light, fonts);
}

fn from(name: []const u8, is_dark: bool, p: Palette, fonts: Fonts) dvui.Theme {
    return .{
        .name = name,
        .dark = is_dark,
        .corner = .square,

        .embedded_fonts = fonts.sources,
        .font_body = fonts.body,
        .font_heading = fonts.body.withWeight(.bold),
        .font_title = fonts.body.withSize(fonts.body.size + 2),
        .font_mono = fonts.mono,

        .focus = p.accent,
        .text_select = p.accent.opacity(0.4),

        // text entries, text layouts, unchecked boxes
        .fill = p.surface,
        .fill_hover = p.raised,
        .fill_press = p.raised,
        .text = p.text,
        .border = p.border,

        .window = .{ .fill = p.bg },
        .control = .{
            .fill = p.raised,
            .fill_hover = p.border,
            .fill_press = p.bg,
        },
        .highlight = solid(p.accent, p),
        .err = solid(p.err, p),
        .app1 = solid(p.ok, p),
        .app2 = solid(p.warn, p),
        .app3 = solid(p.info, p),
    };
}

fn solid(fill: dvui.Color, p: Palette) dvui.Theme.Style {
    return .{
        .fill = fill,
        .fill_hover = fill.lerp(p.bright, 0.2),
        .fill_press = fill.lerp(p.bg, 0.2),
        .text = p.bg,
        .border = fill,
    };
}
