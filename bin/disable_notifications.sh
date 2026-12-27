#!/usr/bin/env bash

if [[ $XDG_SESSION_TYPE == "x11" ]]; then
	xfconf-query -c xfce4-notifyd -p /do-not-disturb -s true
elif [[ $XDG_SESSION_TYPE == "wayland" ]]; then
	swaync-client -dn
fi
