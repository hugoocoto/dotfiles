#
# ~/.bash_profile
#

[[ -f ~/.bashrc ]] && . ~/.bashrc

mkdir -p /tmp/Downloads
ln -sf /tmp/Downloads -t $HOME


if [ "$(tty)" = "/dev/tty1" ]; then
    exec uwsm start -e -D Hyprland hyprland.desktop
fi

[[ "$PWD" == "$HOME" ]] && command -v "todo" &>/dev/null && todo --week



# Added by Antigravity CLI installer
export PATH="/home/hugo/.local/bin:$PATH"
