# -*- mode: bash-ts -*-
# Turn the terminal bell off.
xset b off
# Set a bit faster keyboard rate.
# It means, if you press and hold the key, it reports events faster,
# thus, characters are printed faster.
xset r rate 160 35

# Remap XF86Back и XF86Forward keys to PgUp/PgDn for ThinkPad X220.
# It is important to invoke `setxkbmap' first, because otherwise
# `xmodmap' will not work (it'll like be overwritten by later
# call of `setxkbmap', that is done automatically).
setxkbmap
xmodmap ~/.config/Xmodmap

# Custom keybindings (see ~/.xbindkeysrc).
daemon -o /dev/null xbindkeys
# Start the selection daemon for X11.
daemon -o /dev/null xsd
# Hide X pointer if it hasn't been active for a while.
# sleep(1) is needed as a simple workaround for new version of xhp, which does
# XGrabKeyboard(3), which I believe doesn't really work properly when called
# right after X(7) initialization - the program is running, but the cursor is
# not hidden.
(sleep 1; daemon -o /dev/null xhp) &
# Run email-notifier daemon
daemon -o /dev/null emn

# Start the battery monitor.
# A little delay before execution bacause drawing an X-window
# immediately after startup doesn't always work correctly.
(sleep 1 && batd) &

if which emacs 2>/dev/null; then
	start_cmd="emacs"
elif which tmux 2>/dev/null; then
	if tmux has-session 2>/dev/null; then
		tmux_cmd="tmux attach"
	else
		tmux_cmd="tmux"
	fi
	start_cmd="xterm -e '${tmux_cmd}'"
fi

xrdb -load ~/.Xdefaults
if [ -n "${start_cmd}" ]; then
	${start_cmd} &
fi
exec dwm
