# cliptrans [to] [from]: translates the clipboard text, en from any
# language by default. trans asks google
to=${1:-en}
from=${2:-auto}

text=$(cso | trans -brief -s "$from" -t "$to")

if [[ -z $text ]]; then
	notify-send "Translate" "nothing came back"
	exit 1
fi

printf '%s' "$text" | cs
notify-send "Translated ($from to $to)" "$text"
