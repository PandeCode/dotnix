#!/usr/bin/env bash

# xfce4-notifyd closes every popup but the critical ones when do not disturb
# goes on. with it on already there is nothing to close, and it stays on
dnd() { xfconf-query -c xfce4-notifyd -p /do-not-disturb "$@"; }

if [[ $(dnd) == false ]]; then
	dnd -s true
	dnd -s false
fi
