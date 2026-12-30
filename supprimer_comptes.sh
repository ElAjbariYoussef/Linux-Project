#!/usr/bin/env bash
# Bonus : archive puis supprime les comptes listés dans le CSV.
if [ -z "${BASH_VERSION:-}" ]; then exec bash "$0" "$@"; fi
set -euo pipefail
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib/ui.sh"

DEST=/var/backups/etudiants/supprimes
usage() { echo "Usage : sudo supprimer_comptes.sh [-n] fichier.csv"; }

simulation=0
case ${1:-} in
    -n) simulation=1; shift ;;
    -h) usage; exit 0 ;;
esac
[[ $EUID -eq 0 ]] || die 1 "Ce script doit être lancé en root (sudo)."
[[ $# -eq 1 && -f $1 && -r $1 ]] || { usage >&2; exit 2; }

if ((!simulation)); then
    umask 077
    mkdir -p "$DEST"
    LOG_FILE=/var/log/supprimer_comptes.log
fi

banner "Suppression des comptes" "$(basename "$1")"
if ((!simulation)); then
    read -rp "  Tapez OUI pour confirmer : " reponse
    [[ $reponse == OUI ]] || die 1 "Annulé."
fi
section "Traitement"

supprimes=0 ignores=0 erreurs=0 numero=0
while IFS=';' read -r -u 3 login _ _ groupe _ || [[ -n $login ]]; do
    numero=$((numero + 1))
    ((numero > 1)) || continue
    login=${login%$'\r'} groupe=${groupe%$'\r'}
    [[ -n $login ]] || continue
    if [[ ! $login =~ ^[a-z][a-z0-9]{2,15}$ ]] || ! uid=$(id -u "$login" 2>/dev/null) ||
       ((uid < 1000)) || [[ $(id -gn "$login") != "$groupe" ]]; then
        skip "$login : absent ou protégé"; ignores=$((ignores + 1)); continue
    fi
    if ((simulation)); then
        sim "Archiver puis supprimer $login"; supprimes=$((supprimes + 1)); continue
    fi

    home=$(getent passwd "$login" | cut -d: -f6)
    archive="$DEST/${login}_$(date '+%F_%H%M%S').tar.gz"
    if tar -czf "$archive" -C "$(dirname "$home")" "$(basename "$home")" && userdel -r "$login" 2> >(grep -v "mail spool" >&2); then
        ok "$login archivé et supprimé"; supprimes=$((supprimes + 1))
    else
        fail "$login : échec"; erreurs=$((erreurs + 1))
    fi
done 3<"$1"

section "Bilan"
if ((simulation)); then stat_line "$CYN" "A supprimer" "$supprimes"
else stat_line "$GRN" "Comptes supprimes" "$supprimes"; fi
stat_line "$YLW" "Ignores" "$ignores"
stat_line "$RED" "Erreurs" "$erreurs"
echo
((erreurs == 0))
