#!/usr/bin/env bash
# Archive /home et /srv/groupes, conserve les 7 dernières archives.
if [ -z "${BASH_VERSION:-}" ]; then exec bash "$0" "$@"; fi
set -euo pipefail

SCRIPT="$(readlink -f "${BASH_SOURCE[0]}")"
# shellcheck source=lib/ui.sh
source "$(dirname "$SCRIPT")/lib/ui.sh"

DEST=/var/backups/etudiants
LOG=/var/log/sauvegarde_homes.log
GARDER=7
export PATH=/usr/sbin:/usr/bin:/sbin:/bin

[[ $EUID -eq 0 ]] || die 1 "Ce script doit être lancé en root (sudo)."

case ${1:-} in
    '') ;;
    --cron)  # installe la planification quotidienne à 2h00
        printf '0 2 * * * root "%s" >/dev/null 2>&1\n' "$SCRIPT" >/etc/cron.d/sauvegarde_homes
        chmod 644 /etc/cron.d/sauvegarde_homes
        ok "Planifié chaque jour à 02h00"
        exit 0 ;;
    *) die 2 "Usage : sudo sauvegarde_homes.sh [--cron]" ;;
esac

umask 077
mkdir -p "$DEST"
chmod 700 "$DEST"
LOG_FILE=$LOG

exec 9>/run/lock/sauvegarde_homes.lock
flock -n 9 || die 1 "Une sauvegarde est déjà en cours."

banner "Sauvegarde des étudiants" "$(date '+%d/%m/%Y %H:%M')"
section "Archivage"

sources=()
for d in home srv/groupes; do
    if [[ -d /$d ]]; then sources+=("$d"); info "Source : /$d"; else skip "/$d absent"; fi
done
((${#sources[@]})) || die 1 "Rien à sauvegarder."

archive="$DEST/etudiants_$(date '+%Y-%m-%d_%H%M%S').tar.gz"
trap 'rm -f "$archive.part"' EXIT

# tar renvoie 1 si un fichier change pendant la lecture : simple avertissement
code=0
tar --acls -czf "$archive.part" -C / "${sources[@]}" || code=$?
((code <= 1)) || die 1 "tar a échoué (code $code)"
((code == 0)) || skip "Des fichiers ont changé pendant l'archivage"
tar -tzf "$archive.part" >/dev/null || die 1 "Archive illisible"
mv "$archive.part" "$archive"
ok "Archive vérifiée : $(basename "$archive") ($(du -h "$archive" | cut -f1))"

section "Rotation"
shopt -s nullglob
archives=("$DEST"/etudiants_*.tar.gz)   # triées par date grâce au nom
for ((i = 0; i < ${#archives[@]} - GARDER; i++)); do
    rm -f -- "${archives[i]}"
    info "Supprimée : $(basename "${archives[i]}")"
done
archives=("$DEST"/etudiants_*.tar.gz)
ok "${#archives[@]} archive(s) conservée(s) sur $GARDER"
echo
