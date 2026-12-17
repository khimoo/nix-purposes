{
  description = "Resolve NixOS purposes into configuration requirements";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    {
      lib.purposes = import ./lib/purposes.nix { inherit (nixpkgs) lib; };

      checks = nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed (system: {
        purposes = import ./tests/purposes.nix {
          inherit (self.lib) purposes;
          pkgs = nixpkgs.legacyPackages.${system};
        };
      });
    };
}
