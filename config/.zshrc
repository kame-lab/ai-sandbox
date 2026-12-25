#
# dot.zshrc
#

# PROMPT
source /usr/lib/git-core/git-sh-prompt
GIT_PS1_SHOWDIRTYSTATE=true
GIT_PS1_SHOWSTASHSTATE=true
GIT_PS1_SHOWUNTRACKEDFILES=true
GIT_PS1_SHOWUPSTREAM=auto
setopt prompt_subst
PROMPT='[%F{green}%n@%m%f: %D{%Y-%m-%d %H:%M:%S}: %F{cyan}%1~%f%F{red}$(__git_ps1 "(%s)")%f:%?]%(!.#.$) '

# PATH
export PATH=$PATH:/usr/sbin:/sbin

# History
HISTFILE=$HOME/.zsh-history
HISTSIZE=10000
SAVEHIST=10000

# Pager
export PAGER=less

# Editor. Don't export.
EDITOR=vi

# Command Alias
alias ll='ls -l'
alias la='ls -la'
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'
alias ls='ls -F'
alias less='less -rf'
alias psa='ps auxwww'
alias h='history-all | tail -100'
alias -g L="| less"
alias -g LL='2>&1 | less'
alias -g G='| grep'
alias -g GG='2>&1 | grep'


#
# ZSH Options
#

# History Search
bindkey '^O' history-beginning-search-backward
bindkey '^Y' history-beginning-search-forward

# Show history with "cd -"
setopt auto_pushd

# append history with others
setopt append_history

# expand glob
setopt extended_glob

# show detail of history
function history-all() {
    history -E 1
}

# show command options with TAB key
autoload -U compinit
compinit

# delete duplicated history
#setopt hist_ignore_dups

# share history
setopt share_history

# cd directly
setopt auto_cd

# show prompt on current line
setopt transient_rprompt

# show completion with color
#zstyle ':completion:*' list-colors ''

# disable beep
setopt No_beep

# disable ctrl-S/ctrl-Q
setopt NO_flow_control

# =command ==> which command
setopt equals

# show candidates like ls -F
setopt list_types

# recognize # as comment
setopt interactive_comments

# enable complement after --prefeix=
setopt magic_equal_subst

# show error code if ret != 0
#setopt print_exit_value

# Load local configuration
[ -r ~/.zshrc.local ] && source ~/.zshrc.local
