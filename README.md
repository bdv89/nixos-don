# nixos-don — poste mn-torchatmo

NixOS + KDE Plasma pour une personne qui vient de Windows. Un seul fichier de config
(`configuration.nix`), versions fixées par `flake.lock`, aucun secret.

## Installer sur un PC (efface tout le disque cible)

Depuis un NixOS démarré sur un autre support (clé d'installation ou SSD externe), avec ce dépôt et le
fichier privé `travail-vpn.nmconnection` sous la main :

```bash
DISK=/dev/nvme0n1   # vérifier avec lsblk : TOUT sera effacé
sudo nix-shell -p gptfdisk --run "sgdisk --zap-all -n1:0:+1G -t1:ef00 -c1:MNBOOT -n2:0:0 -t2:8309 -c2:MNCRYPT $DISK"
sudo mkfs.fat -F32 -n MNBOOT ${DISK}p1      # p1/p2 pour NVMe ; 1/2 pour /dev/sdX
# Chiffrement : la phrase est tapée deux fois, sur ce clavier, dans un terminal (jamais dans un script).
sudo cryptsetup luksFormat --type luks2 /dev/disk/by-partlabel/MNCRYPT
sudo cryptsetup open /dev/disk/by-partlabel/MNCRYPT racine
sudo mkfs.ext4 -L MNROOT /dev/mapper/racine
sudo mount /dev/mapper/racine /mnt
sudo mkdir -p /mnt/boot && sudo mount -o umask=077 /dev/disk/by-label/MNBOOT /mnt/boot
sudo mkdir -p /mnt/etc/nixos && sudo rsync -a --exclude=.git --exclude=result ./ /mnt/etc/nixos/
sudo install -D -m600 travail-vpn.nmconnection /mnt/etc/NetworkManager/system-connections/travail-vpn.nmconnection
sudo nixos-install --root /mnt --flake /mnt/etc/nixos#mn-torchatmo --no-root-passwd
```

Les noms `MNBOOT` (label) et `MNCRYPT` (nom de partition GPT) sont obligatoires : la config trouve
les disques par ces noms. Pour un deuxième PC, changer `networking.hostName` avant l'installation.

Autres PC : désactiver Secure Boot dans le BIOS (systemd-boot n'est pas signé).

### Phrase de passe du disque
- Quatre ou cinq mots tirés au hasard, en minuscules, sans accents (le clavier du démarrage est belge ;
  les accents et les touches mortes y sont une source d'erreur). Elle se donne à la personne sur papier.
- Une phrase de secours, gardée par vous seul :
  `sudo cryptsetup luksAddKey /dev/disk/by-partlabel/MNCRYPT` (deux phrases valides : la personne
  peut changer la sienne avec `sudo cryptsetup luksChangeKey /dev/disk/by-partlabel/MNCRYPT`).
- Phrase perdue et pas de secours = disque illisible, définitivement.

## Avant l'installation
- Remplir le contact dans `premiers-pas.html` (`<!-- CONTACT -->`).
- Le profil VPN n'est pas dans ce dépôt public : `travail-vpn.nmconnection` vient d'un emplacement
  privé (ne jamais le committer ici). Son champ `user=` est vide : la personne saisit son identifiant.

## Avant de remettre le PC
- Remplacer le mot de passe `changeme` du compte « utilisateur ».
- Vérifier que « Premiers pas » est visible sur le Bureau.
- Module Zotero pour LibreOffice (Zotero vient de Flatpak, son installeur ne voit pas LibreOffice) :
  dans une session de la personne,
  `unopkg add /var/lib/flatpak/app/org.zotero.Zotero/current/active/files/share/zotero/integration/libreoffice/Zotero_LibreOffice_Integration.oxt`
  (chemin à vérifier avec `find /var/lib/flatpak/app/org.zotero.Zotero -name '*.oxt'`). À refaire si Zotero
  signale un module obsolète.
- Configurer Déjà Dup avec la personne (le SSD a un historique d'erreurs : la sauvegarde n'est pas facultative).
- Tester : Wi-Fi, son, impression, VPN « Travail (VPN) », une vraie prise de main RustDesk depuis l'extérieur, Discover.

## Limites connues
- Personne n'est prévenu à distance d'un échec de mise à jour ou d'une alerte SMART : la personne voit
  seulement une notification (SMART : en anglais).
- RustDesk est la seule voie d'aide à distance ; il exige une session ouverte.

## Entretien
- **Tous les 6 mois** (fin mai et fin novembre), passer `flake.nix` à la nouvelle branche stable
  (`nixos-AA.05` / `nixos-AA.11`) : l'ancienne n'a plus de correctifs un mois après.
  `nix flake update`, construire, tester, puis appliquer sur le PC.
- Les PC suivent la branche `main` de ce dépôt (github:bdv89/nixos-don) : chaque semaine ils prennent
  la config de `main` et la dernière révision de la branche nixpkgs, sans réécrire `flake.lock`.
  **Un push sur `main` atteint tous les PC** : construire avant de pousser
  (`nix build .#nixosConfigurations.mn-torchatmo.config.system.build.toplevel`).
- `/etc/nixos` sur le PC est la copie de l'installation : elle ne sert plus aux mises à jour.
