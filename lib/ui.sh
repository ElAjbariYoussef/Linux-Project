# shellcheck shell=bash
# Affichage et journalisation. À charger avec "source".
if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != dumb ]]; then
    R=$'\e[0m' B=$'\e[1m' D=$'\e[2m'
    RED=$'\e[31m' GRN=$'\e[32m' YLW=$'\e[33m' BLU=$'\e[34m' MAG=$'\e[35m' CYN=$'\e[36m'
else
    R='' B='' D='' RED='' GRN='' YLW='' BLU='' MAG='' CYN=''
fi
LOG_FILE="${LOG_FILE:-}"
log() {
    [[ -n "$LOG_FILE" ]] || return 0
    printf '%s [%s] %s\n' "$(date '+%F %T')" "$1" "$2" >>"$LOG_FILE"
}

line()   { local i; for ((i = 0; i < 56; i++)); do printf '─'; done; }
banner() { printf '\n%s╭%s╮%s\n  %s%s%s\n  %s%s%s\n%s╰%s╯%s\n' \
             "$CYN" "$(line)" "$R" "$B" "$1" "$R" "$D" "$2" "$R" "$CYN" "$(line)" "$R"; }
section(){ printf '\n%s▌%s %s%s%s\n' "$MAG" "$R" "$B" "$1" "$R"; }

ok()    { printf '  %s✔%s %s\n' "$GRN" "$R" "$1"; log OK "$1"; }
info()  { printf '  %s•%s %s\n' "$BLU" "$R" "$1"; log INFO "$1"; }
skip()  { printf '  %s↷ %s%s\n' "$YLW" "$1" "$R"; log IGNORE "$1"; }
sim()   { printf '  %s◌ %s%s\n' "$CYN" "$1" "$R"; log SIMULATION "$1"; }
fail()  { printf '  %s✘ %s%s\n' "$RED" "$1" "$R" >&2; log ERREUR "$1"; }
die()   { fail "$2"; exit "$1"; }

# Ligne de bilan : couleur, libellé ASCII, valeur
stat_line() { printf '  %s●%s %-22s %s%4s%s\n' "$1" "$R" "$2" "$B" "$3" "$R"; }
