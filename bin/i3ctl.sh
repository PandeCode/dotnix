#!/usr/bin/env bash

min_ws=1
max_ws=9

get_current_ws() {
	i3-msg -t get_workspaces | jq '.[] | select(.focused==true) | .num'
}

# one workspace up or down, empty or not, as niri does
smart_workspace_nav() {
	local direction=$1
	local current_ws
	current_ws=$(get_current_ws)
	local target_ws=$((current_ws + direction))

	if ((target_ws >= min_ws && target_ws <= max_ws)); then
		i3-msg workspace "$target_ws"
	fi
}

move_window_basic() {
	local direction=$1
	local current_ws
	current_ws=$(get_current_ws)
	local target_ws=$((current_ws + direction))

	# move the window and follow it, as niri does. on an empty workspace the
	# criteria match nothing, so neither runs
	if ((target_ws >= min_ws && target_ws <= max_ws)); then
		i3-msg "[con_id=\"__focused__\"] move container to workspace $target_ws, focus"
	fi
}

focused_id() {
	i3-msg -t get_tree | jq '.. | objects | select(.focused == true) | .id'
}

# Focus with fallback to workspace navigation. i3 reports success even at
# the edge, so check whether the focus actually moved
focus_or_switch_ws() {
	local dir=$1
	local before
	before=$(focused_id)

	i3-msg -q focus "$dir"
	if [[ $(focused_id) == "$before" ]]; then
		case "$dir" in
		left) smart_workspace_nav -1 ;;
		right) smart_workspace_nav 1 ;;
		up) smart_workspace_nav -1 ;;
		down) smart_workspace_nav 1 ;;
		esac
	fi
}

case "$1" in
focus_l) focus_or_switch_ws left ;;
focus_r) focus_or_switch_ws right ;;
focus_u) focus_or_switch_ws up ;;
focus_d) focus_or_switch_ws down ;;
move_u) move_window_basic -1 ;;
move_d) move_window_basic 1 ;;
*)
	echo "Usage: $0 {focus_{l|r|u|d}|move_{u|d}}"
	exit 1
	;;
esac
