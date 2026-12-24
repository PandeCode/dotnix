#!/usr/bin/env bash
# rofi-menu.sh [machine|all]: the menu on the nixos logo in the bar and on
# super escape shows this machine: the session, networks, audio, modes and
# a rebuild. `all` is super p, the same list with the tools under it, so
# typing finds anything

set -eE

yell() { echo "$0: $*" >&2; }
die() {
	yell "$*"
	exit 111
}
try() { "$@" || die "cannot $*"; }

err_trap() {
	local rc=$? lc="$BASH_COMMAND"
	yell "Command [$lc] exited with code [$rc]"
}

trap err_trap ERR

has() { command -v "$1" >/dev/null; }

theme=$(try rofi-make-config.sh)

esc() {
	local s=${1//&/\&amp;}
	s=${s//</\&lt;}
	echo "${s//>/\&gt;}"
}

# rofi filters on the plain "name hint" and shows the display text, so the
# markup never matches what is typed. -markup-rows parses the plain part
# too, so it is escaped as well
row() {
	printf '%s %s\0display\x1f<span size="large" rise="-1pt">%s</span>  %-15s<span alpha="55%%">%s</span>\n' \
		"$(esc "$2")" "$(esc "$3")" "$1" "$(esc "$2")" "$(esc "$3")"
}

# pick prompt icon name hint...: prints the name picked, nothing on escape
pick() {
	local prompt=$1 rows=("${@:2}") n i
	i=$(for ((n = 0; n < ${#rows[@]}; n += 3)); do row "${rows[@]:n:3}"; done |
		rofi -dmenu -i -markup-rows -no-show-icons -no-custom -format i -p "$prompt" -theme "$theme") || return 0
	echo "${rows[i * 3 + 1]}"
}

# ask prompt: a line of text, nothing on escape
ask() { rofi -dmenu -p "$1" -theme "$theme" </dev/null || true; }

confirm() {
	[[ $(pick "$1 $2?" $'\U000f0156' no "" $'\U000f012c' yes "") == yes ]]
}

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
	case $(pick $'\U000f0425 session' \
		$'\U000f033e' lock "" \
		$'\U000f0904' suspend "" \
		$'\U000f0343' "log out" "asks first" \
		$'\U000f0709' reboot "asks first" \
		$'\U000f0906' "power off" "asks first") in
	lock) exec lock ;;
	suspend) exec systemctl suspend ;;
	"log out") if confirm $'\U000f0343' "log out"; then quit; fi ;;
	reboot) if confirm $'\U000f0709' reboot; then exec systemctl reboot; fi ;;
	"power off") if confirm $'\U000f0906' "power off"; then exec systemctl poweroff; fi ;;
	esac
}

# mode puts "* " before the one that is on and "  " before the rest
modes() {
	local line name err rows=()
	while IFS= read -r line; do
		if [[ $line == '* '* ]]; then
			rows+=($'\U000f043e' "${line:2}" on)
		else
			rows+=($'\U000f043d' "${line:2}" "")
		fi
	done < <(mode)
	name=$(pick $'\U000f050e mode' "${rows[@]}")
	[[ -n $name ]] || return 0
	if err=$(mode "$name" 2>&1); then
		notify-send "Mode" "$name"
	else
		notify-send -u critical "Mode" "$err"
		exit 1
	fi
}

# just switch in a terminal that stays open to show how it went. a machine
# the private flake has is built from there, like the guard in the justfile
rebuild() {
	local flake=${DOTFILES:-$HOME/dotnix}
	[[ -d $HOME/dotnix-private/hosts/$(hostname) ]] && flake=$HOME/dotnix-private
	# bash
	exec "${TERMINAL:-xterm}" -e bash -c "just --justfile ${flake@Q}/justfile switch; read -rsn1 -p 'any key closes this'"
}

# search icon name url: asks for the words and opens url with them on the end
search() {
	local query
	query=$(ask "$1 $2")
	[[ -n $query ]] || return 0
	exec xdg-open "$3$(printf '%s' "$query" | jq -sRr @uri)"
}

nixpkgs() { search $'\U000f1105' nixpkgs "https://search.nixos.org/packages?channel=unstable&query="; }
options() { search $'\U000f13b0' options "https://home-manager-options.extranix.com/?release=master&query="; }
github() { search $'\U000f02a4' github "https://github.com/search?type=repositories&q="; }
youtube() { search $'\U000f05c3' youtube "https://www.youtube.com/results?search_query="; }
firefly_vpn() { exec rofi-exit-node.sh firefly; }
libraries() { exec flib --rofi -theme "$theme"; }

clip() {
	case $(pick $'\U000f014d clip' \
		$'\U000f02e9' image "the clipboard image to a file" \
		$'\U000f1205' "ocr an area" "text in a picked area" \
		$'\U000f113d' "ocr the image" "text in the clipboard image" \
		$'\U000f05ca' translate "the clipboard text to english") in
	image) exec clipimg.sh ;;
	"ocr an area") exec clipocr ;;
	"ocr the image") exec clipocr clip ;;
	translate) exec cliptrans ;;
	esac
}

# waits for rofi to go so it is not what gets picked
color() {
	local picked
	sleep 1
	if [[ -n $WAYLAND_DISPLAY ]]; then
		picked=$(hyprpicker)
	else
		picked=$(xcolor)
	fi
	echo "$picked" | cs
	notify-send "Color" "$picked"
}

# click a window to kill its program, like xkill. escape in niri's pick
# gives null
kill_window() {
	local pid
	if [[ -n $NIRI_SOCKET ]]; then
		pid=$(niri msg --json pick-window | jq -r '.pid // empty')
		if [[ -n $pid ]]; then kill "$pid"; fi
	elif [[ -n $I3SOCK ]]; then
		exec xdotool selectwindow windowkill
	else
		notify-send "Kill" "only on niri and i3"
	fi
}

# one item: group, icon, name, hint and the command or function it runs
groups=() icons=() names=() hints=() commands=()
item() {
	groups+=("$1")
	icons+=("$2")
	names+=("$3")
	hints+=("$4")
	commands+=("$5")
}

item machine $'\U000f0425' session "lock, suspend, log out, reboot, power off" session
item machine $'\U000f05a9' wifi "networks" rofi-wifi-menu
has rofi-bluetooth && item machine $'\U000f00af' bluetooth "devices" rofi-bluetooth
item machine $'\U000f01e7' "exit node" "tailscale and mullvad vpn, by country" rofi-exit-node.sh
[[ $HOSTNAME == firefly ]] || item machine $'\U000f01e7' "firefly vpn" "its exit node, for a while" firefly_vpn
item machine $'\U000f057e' audio "outputs, inputs, streams, mute" rofi-pulse.sh
item machine $'\U000f050e' mode "other versions of this home" modes
item machine $'\U000f1323' rebuild "just switch in a terminal" rebuild

item tool $'\U000f1105' nixpkgs "search packages" nixpkgs
item tool $'\U000f13b0' options "search home-manager options" options
item tool $'\U000f0331' libraries "nixpkgs libraries, copies the attribute" libraries
item tool $'\U000f02a4' github "search repositories" github
item tool $'\U000f05c3' youtube "search videos" youtube
item tool $'\U000f014d' clip "image, ocr, translate" clip
item tool $'\U000f020a' color "pick one off the screen, copies it" color
item tool $'\U000f0e09' wallpaper "next, random, set" rofi-bg.sh
has browser-tabs && item tool $'\U000f04e9' tabs "browser tabs" browser-tabs
has rofi-factorio.sh && item tool $'\U000f020f' factorio "the factory must grow" rofi-factorio.sh
item tool $'\U000f068c' kill "click a window to kill it" kill_window

list=${1:-machine}
case $list in
machine) prompt=$'\uf313'" $HOSTNAME" ;;
all) prompt=$'\U000f0349 find' ;;
*) die "usage: rofi-menu.sh [machine|all]" ;;
esac

rows=()
for i in "${!names[@]}"; do
	[[ $list == all || ${groups[i]} == machine ]] || continue
	rows+=("${icons[i]}" "${names[i]}" "${hints[i]}")
done

name=$(pick "$prompt" "${rows[@]}")
for i in "${!names[@]}"; do
	# escape inside a second menu is not a failure
	if [[ ${names[i]} == "$name" ]]; then "${commands[i]}" || true; fi
done
