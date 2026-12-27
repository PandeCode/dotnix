#!/usr/bin/env bash

if [[ $XDG_SESSION_TYPE == "x11" ]]; then
	xfconf-query -c xfce4-notifyd -p /do-not-disturb -s false
elif [[ $XDG_SESSION_TYPE == "wayland" ]]; then
	swaync-client -df
fi
