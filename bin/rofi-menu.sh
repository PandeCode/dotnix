#!/usr/bin/env bash
# rofi-menu.sh: the menu on the nixos logo in the bar and on super escape.
# the session, the exit node, modes, the clipboard tools and a rebuild of
# this machine, each a second menu or a command

set -e

yell() { echo "$0: $*" >&2; }
die() {
	yell "$*"
	exit 111
}
try() { "$@" || die "cannot $*"; }

exit_trap() {
	local lc="$BASH_COMMAND" rc=$?
	yell "Command [$lc] exited with code [$rc]"
}

trap exit_trap EXIT

theme=$(try rofi-make-config.sh)

# escape in rofi picks nothing, which leaves the menu without a word
menu() { rofi -dmenu -i -p "$1" -theme "$theme" || true; }

confirm() { [[ $(printf '%s\n' no yes | menu "$1?") == yes ]]; }

# the same as the quit key (dotnix.wm.actions.quit), asked from outside the
# window manager. i3 and niri tell their children their socket, rill takes
# no commands, so its session goes through logind
quit() {
	if [[ -n $NIRI_SOCKET ]]; then
		niri msg action quit --skip-confirmation
	elif [[ -n $I3SOCK ]]; then
		i3-msg -q exit
	else
		loginctl terminate-session "${XDG_SESSION_ID:?no session to end}"
	fi
}

session() {
	case $(printf '%s\n' lock suspend "log out" reboot "power off" | menu session) in
	lock) exec lock ;;
	suspend) exec systemctl suspend ;;
	"log out") if confirm "log out"; then quit; fi ;;
	reboot) if confirm reboot; then exec systemctl reboot; fi ;;
	"power off") if confirm "power off"; then exec systemctl poweroff; fi ;;
	esac
}

# mode puts "* " before the one that is on and "  " before the rest
modes() {
	local name err
	name=$(mode | menu mode)
	[[ -n $name ]] || return 0
	name=${name:2}
	if err=$(mode "$name" 2>&1); then
		notify-send "Mode" "$name"
	else
		notify-send -u critical "Mode" "$err"
		exit 1
	fi
}

clip() {
	case $(printf '%s\n' "ocr an area" "ocr the clipboard image" "translate the clipboard" | menu clip) in
	"ocr an area") exec clipocr ;;
	"ocr the clipboard image") exec clipocr clip ;;
	"translate the clipboard") exec cliptrans ;;
	esac
}

# just switch in a terminal that stays open to show how it went. a machine
# with the private flake is built from there, like the guard in the justfile
rebuild() {
	local flake=${DOTFILES:-$HOME/dotnix}
	[[ -d $HOME/dotnix-private ]] && flake=$HOME/dotnix-private
	# bash
	exec "${TERMINAL:-xterm}" -e bash -c "just --justfile ${flake@Q}/justfile switch; read -rsn1 -p 'any key closes this'"
}

case $(printf '%s\n' session "exit node" mode clip rebuild | menu "$HOSTNAME") in
session) session ;;
"exit node") exec rofi-exit-node.sh ;;
mode) modes ;;
clip) clip ;;
rebuild) rebuild ;;
esac
