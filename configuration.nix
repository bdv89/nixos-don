# Poste mn-torchatmo — un seul fichier, aucun secret, aucune donnée personnelle.
# Modifier : changer ce dépôt (github:bdv89/nixos-don) et pousser ; appliquer tout de suite sur un PC :
#   sudo nixos-rebuild boot --flake github:bdv89/nixos-don#mn-torchatmo --refresh
# Installation sur un PC neuf : voir README.md.
{ lib, pkgs, modulesPath, ... }:

{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  # --- Démarrage et disques (par label : marche sur n'importe quel PC UEFI) ---
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;   # /boot (1 Go) ne se remplit pas
    editor = false;            # pas de modification des options de démarrage au clavier
    # Une version qui n'atteint pas l'écran de connexion 3 fois de suite est abandonnée pour la
    # précédente (voir check-ecran-connexion plus bas).
    bootCounting.enable = true;
  };
  boot.loader.efi.canTouchEfiVariables = true;
  # Disque chiffré (LUKS2, Argon2id) : la phrase de passe est demandée au démarrage, dans un écran
  # graphique (plymouth), avec le clavier belge (earlySetup le charge dans l'initrd).
  boot.initrd.luks.devices.racine = {
    device = "/dev/disk/by-partlabel/MNCRYPT";
    allowDiscards = true;      # TRIM sur le SSD (fuite mineure : quels blocs sont vides)
  };
  boot.plymouth.enable = true;
  console.earlySetup = true;
  boot.initrd.availableKernelModules = [
    "xhci_pci" "ahci" "nvme" "uas" "usb_storage" "sd_mod" "sdhci_pci" "rtsx_pci_sdmmc"
  ];
  boot.kernelModules = [ "kvm-intel" "kvm-amd" ];
  hardware.cpu.intel.updateMicrocode = true;
  hardware.cpu.amd.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;
  boot.supportedFilesystems.ntfs = true;   # clés USB et disques formatés sous Windows (exFAT : natif)

  fileSystems."/" = { device = "/dev/mapper/racine"; fsType = "ext4"; };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/MNBOOT";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };
  zramSwap.enable = true;

  # --- Machine, langue, clavier (belge, avec touches mortes comme sous Windows) ---
  networking.hostName = "mn-torchatmo";
  time.timeZone = "Europe/Brussels";
  i18n.defaultLocale = "fr_BE.UTF-8";
  console.keyMap = "be-latin1";
  services.xserver.xkb = { layout = "be"; variant = ""; };

  # --- Bureau KDE Plasma (Wayland) ---
  services.desktopManager.plasma6.enable = true;
  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    autoNumlock = true;        # pavé numérique actif dès l'écran de connexion
  };
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    elisa   # VLC lit déjà la musique
    krdp    # bureau à distance non utilisé (RustDesk) : évite un réglage déroutant
  ];
  # Un démarrage ne compte comme réussi que si l'écran de connexion tourne encore 20 s après.
  systemd.services.check-ecran-connexion = {
    description = "Vérifie que l'écran de connexion fonctionne";
    requiredBy = [ "boot-complete.target" ];
    before = [ "boot-complete.target" ];
    after = [ "display-manager.service" ];
    requires = [ "display-manager.service" ];
    serviceConfig.Type = "oneshot";
    script = "sleep 20; ${pkgs.systemd}/bin/systemctl is-active --quiet display-manager.service";
  };
  # Indexation des fichiers : noms seulement (le contenu satureait le disque des heures durant).
  environment.etc."xdg/baloofilerc".text = "[General]\nonly basic indexing=true\n";
  # Disposition clavier déclarée aussi pour KDE (sinon « Appliquer » dans Clavier peut passer en US).
  environment.etc."xdg/kxkbrc".text = "[Layout]\nLayoutList=be\nUse=true\n";
  # Pavé numérique allumé aussi dans la session (0 = allumé).
  environment.etc."xdg/kcminputrc".text = "[Keyboard]\nNumLock=0\n";

  # --- Compte ---
  # Mot de passe initial « changeme » : à remplacer à la remise du PC
  # (Configuration du système → Utilisateurs, ou `passwd` dans un terminal).
  users.users.utilisateur = {
    isNormalUser = true;
    description = "Utilisateur";
    extraGroups = [ "wheel" "networkmanager" "lp" "scanner" ];
    initialPassword = "changeme";
  };

  # Guide « Premiers pas » sur le Bureau, posé à l'ouverture de session avec les droits
  # de l'utilisateur (une règle système créerait le dossier Desktop au nom de root).
  systemd.user.tmpfiles.users.utilisateur.rules = [
    "L+ \"%h/Desktop/Premiers pas.html\" - - - - ${./premiers-pas.html}"
  ];

  # --- Réseau : Wi-Fi + VPN L2TP/IPsec du travail ---
  networking.networkmanager = {
    enable = true;
    plugins = [ pkgs.networkmanager-l2tp ];
    # Le profil « Travail (VPN) » n'est pas dans ce dépôt public : il est copié à l'installation
    # depuis un fichier privé (README, étape VPN).
  };
  services.strongswan = {
    enable = true;
    secrets = [ "ipsec.d/ipsec.nm-l2tp.secrets" ];
  };
  environment.etc."strongswan.conf".text = "";
  systemd.tmpfiles.rules = [ "d /var/lib/ipsec.d 0700 root root -" ];

  # --- Matériel courant ---
  services.pipewire = { enable = true; pulse.enable = true; alsa.enable = true; };
  hardware.bluetooth.enable = true;
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];  # vidéo décodée par la puce Intel
  services.printing = { enable = true; drivers = [ pkgs.gutenprint pkgs.hplip ]; };
  services.ipp-usb.enable = true;                         # imprimantes/scanners USB modernes
  hardware.sane.extraBackends = [ pkgs.sane-airscan ];    # scanners réseau sans pilote
  services.avahi = { enable = true; nssmdns4 = true; openFirewall = true; };
  hardware.sane.enable = true;
  services.fwupd.enable = true;
  services.gvfs.enable = true;   # Déjà Dup : sauvegarde vers un partage réseau
  # Santé du disque : une notification de bureau si le SSD montre des signes de panne.
  # -M daily : l'alerte est répétée chaque jour (sinon une alerte émise avant l'ouverture de session est perdue).
  services.smartd = {
    enable = true;
    defaults.monitored = "-a -M daily";
    notifications.systembus-notify.enable = true;
  };

  # --- Applications ---
  programs.firefox = {
    enable = true;
    languagePacks = [ "fr" ];
    preferences."intl.locale.requested" = "fr-BE,fr";
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DontCheckDefaultBrowser = true;
      ExtensionSettings = {
        "uBlock0@raymondhill.net" = {            # bloqueur de publicités
          installation_mode = "force_installed";
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi";
        };
        "fr-dicollecte@dictionaries.addons.mozilla.org" = {   # correcteur orthographique français
          installation_mode = "force_installed";
          install_url = "https://addons.mozilla.org/firefox/downloads/latest/dictionnaire-francais1/latest.xpi";
        };
        "zotero@chnm.gmu.edu" = {                # bouton « Enregistrer dans Zotero »
          installation_mode = "force_installed";
          install_url = "https://www.zotero.org/download/connector/dl?browser=firefox";
        };
      };
    };
  };

  programs.thunderbird = {
    enable = true;
    languagePacks = [ "fr" ];
    preferences."intl.locale.requested" = "fr-BE,fr";
    policies.DisableTelemetry = true;
  };

  # Polices Microsoft (Arial, Times, Calibri, Cambria…) : les .docx/.xlsx reçus gardent leur mise en page.
  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "corefonts" "vista-fonts" ];
  fonts.packages = [ pkgs.corefonts pkgs.vista-fonts ];

  environment.systemPackages = with pkgs; [
    libreoffice-qt
    hunspellDicts.fr-moderne
    vlc
    kdePackages.kcalc         # calculatrice
    kdePackages.skanpage      # numérisation (scanner)
    deja-dup                  # sauvegarde des documents vers une clé, un disque ou un cloud
    rustdesk-flutter          # aide à distance (comme TeamViewer / AnyDesk)
    git                       # requis par nixos-rebuild --flake
  ];

  # --- Magasin d'applications : Discover avec le catalogue Flathub ---
  services.flatpak.enable = true;
  # Le fichier du catalogue est dans le store : l'ajout marche même sans réseau au démarrage.
  systemd.services.flathub = {
    description = "Ajoute le catalogue Flathub";
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    script = "${pkgs.flatpak}/bin/flatpak remote-add --if-not-exists flathub ${./flathub.flatpakrepo}";
  };

  # Zotero vient de Flathub : nixpkgs ne le précompile plus (moteur Firefox ESR 140 en fin de vie),
  # le PC devrait sinon le recompiler à chaque mise à jour. Installé dès que le réseau est là.
  systemd.services.zotero-install = {
    description = "Installe Zotero depuis Flathub";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" "flathub.service" ];
    requires = [ "flathub.service" ];
    restartIfChanged = false;               # un rebuild hors ligne ne doit pas échouer
    serviceConfig = { Type = "oneshot"; Restart = "on-failure"; RestartSec = "10min"; };
    unitConfig = {
      StartLimitIntervalSec = 0;            # réessaie jusqu'à ce que le Wi-Fi soit configuré
      ConditionPathExists = "!/var/lib/zotero-installe";  # une seule fois : désinstallable
    };
    script = ''
      ${pkgs.flatpak}/bin/flatpak install --noninteractive --or-update flathub org.zotero.Zotero
      touch /var/lib/zotero-installe
    '';
  };

  # --- Mises à jour automatiques ---
  # Réessai toutes les 20 min en cas d'échec : au démarrage, le Wi-Fi n'est souvent
  # connecté qu'après l'ouverture de session.
  systemd.services.flatpak-update = {
    description = "Mise à jour des applications Flatpak";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig = { Type = "oneshot"; Restart = "on-failure"; RestartSec = "20min"; };
    unitConfig = { StartLimitIntervalSec = "1d"; StartLimitBurst = 6; };
    script = ''
      ${pkgs.flatpak}/bin/flatpak update --noninteractive
      ${pkgs.flatpak}/bin/flatpak uninstall --unused --noninteractive
    '';
  };
  systemd.timers.flatpak-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnCalendar = "weekly"; Persistent = true; RandomizedDelaySec = "1h"; };
  };

  # Système : chaque semaine, appliqué au redémarrage suivant (comme Windows Update).
  # Problème après une mise à jour : choisir la version précédente dans le menu de démarrage.
  system.autoUpgrade = {
    enable = true;
    # Le PC suit le dépôt public : un push sur main atteint tous les PC à leur mise à jour suivante.
    # nixpkgs avance à la dernière révision de la branche choisie dans flake.nix.
    flake = "github:bdv89/nixos-don#mn-torchatmo";
    flags = [ "--update-input" "nixpkgs" "--no-write-lock-file" "-L" ];
    upgrade = false;          # pas de canaux : tout vient du flake
    operation = "boot";
    dates = "weekly";
    randomizedDelaySec = "45min";
    persistent = true;
  };
  systemd.services.nixos-upgrade = {
    serviceConfig = {
      Restart = "on-failure"; RestartSec = "20min";
      CPUSchedulingPolicy = "idle"; Nice = 19; IOSchedulingClass = "idle";
    };
    unitConfig = { StartLimitIntervalSec = "1d"; StartLimitBurst = 6; };
  };
  # Rappel de redémarrage : sans lui, une mise à jour prête attend indéfiniment (veille au capot).
  systemd.user.services.rappel-redemarrage = {
    description = "Rappel : redémarrer pour terminer les mises à jour";
    serviceConfig.Type = "oneshot";
    script = ''
      [ "$(readlink -f /run/booted-system)" = "$(readlink -f /nix/var/nix/profiles/system)" ] && exit 0
      ${pkgs.libnotify}/bin/notify-send -a "Mises à jour" -i system-reboot \
        "Mises à jour prêtes" "Redémarrez le PC quand cela vous arrange pour les terminer."
    '';
  };
  systemd.user.timers.rappel-redemarrage = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnStartupSec = "10min"; OnUnitActiveSec = "4h"; };
  };

  # --- Nix : flakes, nettoyage, robustesse aux coupures de courant ---
  nix.channel.enable = false;
  # Les mises à jour et le nettoyage passent après le travail de la personne. Ils tournent en root
  # sans passer par nix-daemon : la priorité se règle donc sur leurs unités (et sur le démon pour le reste).
  nix.daemonCPUSchedPolicy = "idle";
  nix.daemonIOSchedClass = "idle";
  systemd.services.nix-gc.serviceConfig = { CPUSchedulingPolicy = "idle"; Nice = 19; IOSchedulingClass = "idle"; };
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    fsync-store-paths = true;
  };
  # 30 jours : la version de secours reste disponible même si le PC est resté éteint longtemps.
  nix.gc = {
    automatic = true;
    dates = "Sun 12:00";
    randomizedDelaySec = "1h";
    options = "--delete-older-than 30d";
  };

  system.stateVersion = "25.11";
}
