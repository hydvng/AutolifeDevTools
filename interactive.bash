# Interactive Bash settings for the developer's persistent HOME.
[[ $- == *i* ]] || return
shopt -s histappend
HISTCONTROL=ignoreboth
PROMPT_COMMAND+=('history -a')

# Up/down walk commands matching the text before the cursor.
for seq in '\e[A' '\eOA'; do bind "\"$seq\": history-search-backward"; done
for seq in '\e[B' '\eOB'; do bind "\"$seq\": history-search-forward"; done
unset seq
