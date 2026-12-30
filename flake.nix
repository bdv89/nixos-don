{
  description = "Poste mn-torchatmo : NixOS + KDE Plasma, propre et reproductible";

  # Branche stable (à changer tous les 6 mois : nixos-AA.05 / nixos-AA.11) ; la révision exacte est fixée par flake.lock (avancée par les mises à jour auto).
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { nixpkgs, ... }: {
    nixosConfigurations.mn-torchatmo = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [ ./configuration.nix ];
    };
  };
}
