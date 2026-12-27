# clipocr [area|clip]: reads the text in a picked area of the screen, or in
# the clipboard image, into the clipboard
mode=${1:-area}

case $mode in
area | clip) ;;
*)
	echo "usage: clipocr [area|clip]" >&2
	exit 2
	;;
esac

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
image=$tmp/ocr.png

if [[ $mode == clip ]]; then
	csoi "$image" >/dev/null
elif [[ -n ${WAYLAND_DISPLAY:-} ]]; then
	# escape cancels: read nothing
	geometry=$(pick-region) || exit 0
	grim -g "$geometry" "$image"
else
	geometry=$(pick-region) || exit 0
	maim --hidecursor --geometry "$geometry" "$image"
fi

text=$(tesseract "$image" - -l eng)

if [[ -z ${text//[[:space:]]/} ]]; then
	notify-send "OCR" "no text found"
	exit 1
fi

printf '%s' "$text" | cs
notify-send "OCR" "$text"
