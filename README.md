# Gestion des comptes étudiants


## Utilisation (depuis bash, zsh ou fish)

    sudo apt install acl openssl
    chmod +x *.sh
    sudo ./creer_comptes.sh -n etudiants.csv       # simulation
    sudo ./creer_comptes.sh etudiants.csv          # création
    sudo ./creer_comptes.sh -s zsh etudiants.csv   # comptes avec zsh
    sudo ./sauvegarde_homes.sh                     # sauvegarde
    sudo ./sauvegarde_homes.sh --cron              # planification
    sudo ./supprimer_comptes.sh -n etudiants.csv   # bonus

Les scripts s'exécutent avec bash grâce au shebang. Ne pas lancer `fish script.sh`.
Garder le dossier `lib/` à côté des scripts, dans un emplacement modifiable par root seul
avant d'activer cron (par exemple `/usr/local/sbin/comptes/`).

## Ligne cron (/etc/cron.d, avec le champ utilisateur)

    0 2 * * * root "/usr/local/sbin/comptes/sauvegarde_homes.sh" >/dev/null 2>&1

## Complétion (facultatif)

- bash : `source completions/comptes.bash`
- zsh : ajouter `completions/` à `fpath` avant `compinit`
- fish : copier le fichier `.fish` dans `~/.config/fish/completions/`

La complétion concerne la commande tapée sans `sudo` ou via la complétion de `sudo`.
