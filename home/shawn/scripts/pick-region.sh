# pick-region [option ...]: slurp on wayland and slop on x11 in the theme's
# colors. prints what grim and maim take, -f works the same in both

# the dark palette, for when the theme's files are gone
palette_bg=#101215
palette_accent=#61afef
# shellcheck source=/dev/null
source ~/.config/stylix/palette.sh 2>/dev/null || true

if [[ -n ${WAYLAND_DISPLAY:-} ]]; then
	exec slurp -b "${palette_bg}80" -B "${palette_bg}80" -s "${palette_bg}00" \
		-c "$palette_accent" "$@"
fi

# slop takes 0 to 1 for each channel
hex=${palette_accent#"#"}
color=""
for channel in "${hex:0:2}" "${hex:2:2}" "${hex:4:2}"; do
	color+=$(printf '0.%03d,' $((16#$channel * 999 / 255)))
done
exec slop -q -b 2 -c "${color%,}" "$@"
