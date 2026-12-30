#!/usr/bin/env bash
# Crée les comptes étudiants et les répertoires de groupe à partir d'un CSV.
# Relance avec bash si le script est appelé par "sh" ou "zsh".
if [ -z "${BASH_VERSION:-}" ]; then exec bash "$0" "$@"; fi
set -euo pipefail

DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
# shellcheck source=lib/ui.sh
source "$DIR/lib/ui.sh"

LOG=/var/log/creer_comptes.log
IDENTIFIANTS=/root/identifiants_initiaux.csv
GROUPES=/srv/groupes

usage() {
    cat <<FIN
${B}Usage${R} : sudo $(basename "$0") [-n] [-s bash|zsh|fish] fichier.csv

  -n         simulation : affiche sans rien modifier
  -s SHELL   shell de connexion des nouveaux comptes (défaut : bash)
  -h         cette aide

Format du CSV : login;nom;prenom;groupe (avec en-tête)
Codes : 0 succès, 1 non root ou erreur, 2 mauvais arguments
FIN
}

simulation=0
shell_nom=bash
while getopts ':ns:h' opt; do
    case $opt in
        n) simulation=1 ;;
        s) shell_nom=$OPTARG ;;
        h) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

[[ $EUID -eq 0 ]] || die 1 "Ce script doit être lancé en root (sudo)."
[[ $# -eq 1 && -f $1 && -r $1 ]] || { usage >&2; exit 2; }
csv=$1

case $shell_nom in
    bash) shell_login=/bin/bash ;;
    zsh|fish)
        shell_login=$(command -v "$shell_nom") || die 2 "$shell_nom n'est pas installé."
        grep -qxF "$shell_login" /etc/shells || die 2 "$shell_login absent de /etc/shells." ;;
    *) die 2 "Shell non pris en charge : $shell_nom" ;;
esac

# En simulation, rien n'est écrit, pas même le journal
if ((!simulation)); then
    umask 077
    LOG_FILE=$LOG
    touch "$LOG" "$IDENTIFIANTS"
    chmod 600 "$LOG" "$IDENTIFIANTS"
fi

crees=0 ignores=0 erreurs=0
declare -A groupes_vus=()

# Crée le groupe et son répertoire partagé
preparer_groupe() {
    local g=$1 gid rep="$GROUPES/$1"
    [[ -z ${groupes_vus[$g]:-} ]] || return 0

    if getent group "$g" >/dev/null; then
        gid=$(getent group "$g" | cut -d: -f3)
        ((gid >= 1000)) || { fail "Groupe système refusé : $g"; return 1; }
    elif ((simulation)); then
        sim "Créer le groupe $g"
    else
        groupadd "$g" || { fail "Création du groupe $g impossible"; return 1; }
        ok "Groupe $g créé"
    fi

    if ((simulation)); then
        sim "Préparer $rep (root:$g, 2770)"
    else
        { install -d -m 755 "$GROUPES" &&
          install -d "$rep" &&
          chown "root:$g" "$rep" &&
          chmod 2770 "$rep"; } || { fail "Répertoire $rep impossible"; return 1; }
        # L'ACL par défaut rend les nouveaux fichiers modifiables par le groupe
        if ! setfacl -m d:u::rwx,d:g::rwx,d:o::--- "$rep" 2>/dev/null; then
            fail "ACL non appliquée sur $rep (installer le paquet acl)"
            erreurs=$((erreurs + 1))
        fi
        ok "Répertoire $rep prêt"
    fi
    groupes_vus[$g]=1
}

creer_compte() {
    local login=$1 nom=$2 prenom=$3 groupe=$4 mdp home="/home/$1"

    if [[ ! $login =~ ^[a-z][a-z0-9]{2,15}$ ]]; then
        fail "Login invalide : '$login'"; return 1
    fi
    if [[ ! $groupe =~ ^[a-z][a-z0-9_-]{0,30}$ || -z $nom || -z $prenom || "$nom$prenom" == *:* ]]; then
        fail "$login : ligne incomplète ou invalide"; return 1
    fi

    preparer_groupe "$groupe" || return 1

    if id "$login" &>/dev/null; then
        skip "$login existe déjà, non modifié"; return 3
    fi
    if ((simulation)); then
        sim "Créer $login ($prenom $nom, groupe $groupe, $shell_nom)"; return 0
    fi
    [[ ! -e $home ]] || { fail "$login : $home existe déjà"; return 1; }

    mdp=$(openssl rand -base64 12) || { fail "$login : mot de passe non généré"; return 1; }
    useradd -m -d "$home" -s "$shell_login" -c "$prenom $nom" -g "$groupe" "$login" ||
        { fail "$login : useradd a échoué"; return 1; }

    # En cas d'échec, on annule le compte pour pouvoir relancer le script
    if ! { printf '%s:%s\n' "$login" "$mdp" | chpasswd &&
           chage -d 0 "$login" &&
           chmod 700 "$home" &&
           printf '%s;%s\n' "$login" "$mdp" >>"$IDENTIFIANTS"; }; then
        userdel -r "$login" &>/dev/null || true
        fail "$login : configuration échouée, compte annulé"; return 1
    fi
    ok "$(printf '%-16s %s %s [%s]' "$login" "$prenom" "$nom" "$groupe")"
}

mode="exécution réelle"
((!simulation)) || mode="SIMULATION, aucune modification"
banner "Création des comptes étudiants" "$(basename "$csv") · $mode"
log INFO "Début ($csv, $mode)"
section "Traitement"

numero=0
while IFS=';' read -r login nom prenom groupe _ || [[ -n $login ]]; do
    numero=$((numero + 1))
    ((numero > 1)) || continue
    groupe=${groupe%$'\r'}
    login=${login%$'\r'}
    [[ -n "$login$nom$prenom$groupe" ]] || continue

    code=0
    creer_compte "$login" "$nom" "$prenom" "$groupe" || code=$?
    case $code in
        0) crees=$((crees + 1)) ;;
        3) ignores=$((ignores + 1)) ;;
        *) erreurs=$((erreurs + 1)) ;;
    esac
done <"$csv"

section "Bilan"
libelle="Comptes créés"; ((!simulation)) || libelle="Comptes à créer"
# printf compte les octets : libellés alignés à la main
printf '  %s●%s %s%*s %s%4d%s\n' "$GRN" "$R" "$libelle" $((22 - ${#libelle})) '' "$B" "$crees" "$R"
stat_line "$YLW" "Existants (ignores)" "$ignores"
stat_line "$RED" "Erreurs" "$erreurs"
log INFO "Bilan : crees=$crees ignores=$ignores erreurs=$erreurs"
((simulation)) || printf '\n  %sIdentifiants : %s\n  Journal      : %s%s\n' "$D" "$IDENTIFIANTS" "$LOG" "$R"
echo
((erreurs == 0))
