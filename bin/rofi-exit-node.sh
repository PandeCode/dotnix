#!/usr/bin/env bash
# rofi-exit-node.sh: send traffic through a tailscale exit node (mullvad
# included) by country and city, or stop. lan stays reachable either way.
# `rofi-exit-node.sh now` only prints the one in use, for the bar.
# `rofi-exit-node.sh firefly` does it on firefly over ssh, for a while

set -e

host=$1
[[ $host == now ]] && host=

on() {
	if [[ -n $host ]]; then
		# ssh hands the words to a shell there, so they go quoted
		ssh -o BatchMode=yes -o ConnectTimeout=5 "$host" "${*@Q}"
	else
		"$@"
	fi
}

fail() {
	notify-send -u critical "Exit node${host:+ on $host}" "$1"
	exit 1
}

if ! status=$(on tailscale status --json); then
	[[ -n $host ]] && fail "tailscale status over ssh failed"
	exit 1
fi

menu() { rofi -dmenu -i -p "$1" -theme "$theme"; }

# online exit nodes as "country<TAB>city<TAB>ip", own machines under "tailnet"
nodes=$(jq -r '.Peer[]? | select(.ExitNodeOption and .Online)
	| [.Location.Country // "tailnet", .Location.City // .HostName, .TailscaleIPs[0]]
	| @tsv' <<<"$status" | sort)

now=$(jq -r '.Peer[]? | select(.ExitNode)
	| "\(.Location.Country // "tailnet") \(.Location.City // .HostName)"' <<<"$status")

if [[ $1 == now ]]; then
	echo "${now:-off}"
	exit 0
fi

[[ -n $nodes || -n $now ]] ||
	fail "no exit nodes online. mullvad is given to each machine in the tailscale admin console"

theme=$(rofi-make-config.sh)

use() {
	local err
	err=$(on tailscale set --exit-node="$1" --exit-node-allow-lan-access="$2" 2>&1) || fail "$err"
	notify-send "Exit node${host:+ on $host}" "$3"
	# custom/exit in the bar reruns on signal 8, not just every 15 s
	[[ -n $host ]] || pkill -RTMIN+8 waybar || true
}

# asks how long, then leaves a timer on the host that turns the exit node off.
# it is set before the node, so a dropped connection can't leave it on
limit() {
	local time err
	time=$(printf '%s\n' 1h 2h 4h 8h "until off" | menu "$host for") || exit 0
	on systemctl --user stop exit-node-off.timer 2>/dev/null || true
	[[ $time != "until off" ]] || return 0
	err=$(on systemd-run --user --collect --unit=exit-node-off --on-active="$time" \
		tailscale set --exit-node= --exit-node-allow-lan-access=false 2>&1) || fail "$err"
	span=", $time"
}

country=$({
	[[ -n $now ]] && echo off
	echo fastest
	cut -f1 <<<"$nodes" | uniq
} | menu "${host:+$host: }${now:-off}")

case "$country" in
"") exit 0 ;;
off) use "" false off ;;
fastest)
	name=$(on tailscale exit-node suggest | sed -n 's/^Suggested exit node: //p')
	[[ -n $name ]] || fail "no suggestion"
	[[ -z $host ]] || limit
	use "$name" true "$name$span"
	;;
*)
	city=$(awk -F'\t' -v c="$country" '$1 == c { print $2 }' <<<"$nodes" | uniq | menu "$country")
	[[ -n $city ]] || exit 0
	# nodes in one city are the same to us, take any of them
	ip=$(awk -F'\t' -v c="$country" -v t="$city" '$1 == c && $2 == t { print $3 }' <<<"$nodes" | shuf -n1)
	[[ -z $host ]] || limit
	use "$ip" true "$country, $city$span"
	;;
esac
