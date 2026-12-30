_creer_comptes() {
    local cur=${COMP_WORDS[COMP_CWORD]} prev=${COMP_WORDS[COMP_CWORD-1]}
    if [[ $prev == -s ]]; then mapfile -t COMPREPLY < <(compgen -W 'bash zsh fish' -- "$cur")
    elif [[ $cur == -* ]]; then mapfile -t COMPREPLY < <(compgen -W '-n -s -h' -- "$cur")
    else compopt -o default; COMPREPLY=(); fi
}
complete -F _creer_comptes creer_comptes.sh ./creer_comptes.sh
