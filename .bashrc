# ~/.bashrc

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

set -o vi
shopt -s autocd
shopt -s cdspell
shopt -s dirspell

bind 'set completion-ignore-case on'
bind 'set show-all-if-ambiguous on'
bind 'set colored-stats on'
bind 'set colored-completion-prefix on'

HISTCONTROL=ignoreboth:erasedups
HISTSIZE=10000
HISTFILESIZE=20000
shopt -s histappend

PROMPT_COMMAND="history -a; history -n; $PROMPT_COMMAND"

bind '"\C-p": history-search-backward'
bind '"\C-n": history-search-forward'

alias pm='pm --color'
alias ls='ls --color=auto'
alias la='ls -lhA --color=auto'
alias grep='grep --color=auto'
alias cd..='cd ..'
alias ga='git add .'
alias gp='git push'
alias za='zathura --fork'
alias opencode='EXPERIMENTAL=true opencode'
alias claude='CLAUDE_CODE_SUBAGENT_MODEL=sonnet claude --model opus --advisor opus'

#
#   CESGA
#
export CESGA_USER="curso1531"
export CESGA_LOGIN=~/.cesga_login 
alias cesga-vpn="cat $CESGA_LOGIN | base64 | xargs sudo snx-rs -s secure.cesga.es -u $CESGA_USER -o vpn -e ssl -p"
# alias cesga-ssh='foot sh -c "TERM=xterm ssh -t $CESGA_USER@ft3.cesga.es tmux new-session -A -s Home"' # tmux version
alias cesga-ssh='TERM=xterm ssh -t $CESGA_USER@ft3.cesga.es'
alias cesga-isf="cd ~/Documents/tfg && isf . $CESGA_USER@ft3.cesga.es:tfg"
alias cesga-isf-fsp="cd ~/uni/fsp && isf . $CESGA_USER@ft3.cesga.es:fsp"

export EDITOR='nvim'
export LESS='-R --use-color -Dd+r -Du+b'
export MANPAGER="nvim +Man!"
export MANROFFOPT="-P -c"
export XDG_DATA_HOME="$HOME/.local/share"

export PATH="$HOME/.local/bin:$PATH"
export PATH="$PATH:$HOME/.cargo/bin"
export PATH="$PATH:$HOME/.local/share/pm/bin" # https://github.com/hugoocoto/pm
export JAVA_HOME=/usr/lib/jvm/default
export JDTLS_HOME=/usr/share/java/jdtls

PS1='\[\033[30;1m\]\w\[\033[0m\] '

function command_not_found_handle() {
    if [[ -x "$HOME/code/lang/a.out" ]]; then
        echo -e "\e[31m$(compgen -c | "$HOME/code/lang/a.out" "$1")\e[0m"
    else
        printf 'bash: %s: command not found\n' "$1" >&2
        return 127
    fi
}

function openrepo(){
    url=$(git remote get-url origin 2>/dev/null)
    [ -n "$url" ] && xdg-open "$url"
}

function gc(){
    if [[ -n "$*" ]]; then
        git commit -m "$*"
    else
        git commit -e
    fi
}

