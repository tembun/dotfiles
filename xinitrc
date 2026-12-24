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
xmodmap "${HOME}/.config/Xmodmap"

xrdb -load "${HOME}/.Xdefaults"

X_DAEMONS="xbindkeys xsd xhp emn"
DAEMONS="${X_DAEMONS}"
for daemon in ${DAEMONS}; do
	if pgrep -qf "${daemon}"; then
		continue
	fi
	daemon -o /dev/null "${daemon}"
done

EMACS="emacs"
TMUX="tmux"
XTERM="xterm"
if which "${EMACS}" 2>/dev/null; then
	start_cmd="${EMACS}"
elif which "${TMUX}" 2>/dev/null; then
	if "${TMUX}" has-session 2>/dev/null; then
		tmux_cmd="${TMUX} attach"
	else
		tmux_cmd="${TMUX}"
	fi
	start_cmd="${XTERM} -e '${tmux_cmd}'"
fi

if [ -n "${start_cmd}" ]; then
	${start_cmd} &
fi

WM="dwm"
"${WM}"

for daemon in ${DAEMONS}; do
	pkill -f "${daemon}"
done
