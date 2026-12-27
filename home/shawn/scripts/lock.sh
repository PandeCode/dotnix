if pgrep -x hyprlock >/dev/null || pgrep -x i3lock >/dev/null; then
	exit 0
fi

# the dark palette, so it still locks when the theme's files are gone
palette_bg=#101215
palette_surface=#1b1e21
palette_border=#3a3d41
palette_muted=#888c90
palette_text=#d4d7dc
palette_bright=#f1f4fa
palette_accent=#61afef
palette_warn=#f9e2af
palette_error=#f38ba8
# shellcheck source=/dev/null
source ~/.config/stylix/palette.sh 2>/dev/null || true

if [[ -z ${WAYLAND_DISPLAY:-} ]]; then
	exec i3lock --nofork --color="${palette_bg#"#"}"
fi

font=$(cat ~/.config/stylix/font 2>/dev/null || echo sans-serif)

wallpaper=$(SILENT=1 wall get-last 2>/dev/null || true)
config=$(mktemp)
trap 'rm -f "$config"' EXIT

cat >"$config" <<CONFIG
background {
	path = ${wallpaper:-screenshot}
	color = rgb(${palette_bg#"#"})
	blur_passes = 3
	blur_size = 5
	zindex = -2
}

# keeps the text readable on any wallpaper
shape {
	size = 640, 280
	color = rgb(${palette_surface#"#"})
	rounding = 0
	border_size = 1
	border_color = rgb(${palette_border#"#"})
	position = 0, 0
	halign = center
	valign = center
	zindex = -1
}

input-field {
	size = 300, 60
	outline_thickness = 4
	rounding = 0
	dots_center = true
	outer_color = rgb(${palette_accent#"#"})
	inner_color = rgb(${palette_bg#"#"})
	font_color = rgb(${palette_text#"#"})
	check_color = rgb(${palette_warn#"#"})
	fail_color = rgb(${palette_error#"#"})
	font_family = $font
	fade_on_empty = true
	placeholder_text = <span foreground="#$palette_muted">Password...</span>
	position = 0, -20
	halign = center
}

label {
	text = <b>\$USER</b>
	color = rgb(${palette_bright#"#"})
	font_family = $font
	font_size = 20
	position = 0, -100
	halign = center
}

label {
	text = $(date +"%A, %B %d - %I:%M %p")
	color = rgb(${palette_text#"#"})
	font_family = $font
	font_size = 16
	position = 0, 100
	halign = center
}
CONFIG

hyprlock --config "$config"
