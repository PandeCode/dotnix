#!/usr/bin/env bash
# rofi-exit-node.sh: send traffic through a tailscale exit node (mullvad
# included) by country and city, or stop. lan stays reachable either way.
# `rofi-exit-node.sh now` only prints the one in use, for the bar

set -e

status=$(tailscale status --json)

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

theme=$(rofi-make-config.sh)

use() {
	local err
	if err=$(tailscale set --exit-node="$1" --exit-node-allow-lan-access="$2" 2>&1); then
		notify-send "Exit node" "$3"
		# custom/exit in the bar reruns on signal 8, not just every 15 s
		pkill -RTMIN+8 waybar || true
	else
		notify-send -u critical "Exit node" "$err"
		exit 1
	fi
}

country=$({
	[[ -n $now ]] && echo off
	echo fastest
	cut -f1 <<<"$nodes" | uniq
} | menu "${now:-off}")

case "$country" in
"") exit 0 ;;
off) use "" false off ;;
fastest)
	name=$(tailscale exit-node suggest | sed -n 's/^Suggested exit node: //p')
	[[ -n $name ]] || { notify-send "Exit node" "no suggestion" && exit 1; }
	use "$name" true "$name"
	;;
*)
	city=$(awk -F'\t' -v c="$country" '$1 == c { print $2 }' <<<"$nodes" | uniq | menu "$country")
	[[ -n $city ]] || exit 0
	# nodes in one city are the same to us, take any of them
	ip=$(awk -F'\t' -v c="$country" -v t="$city" '$1 == c && $2 == t { print $3 }' <<<"$nodes" | shuf -n1)
	use "$ip" true "$country, $city"
	;;
esac
