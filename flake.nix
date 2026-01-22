{
  description = "Claude Code configuration as a reusable home-manager module";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      homeManagerModules = {
        default = self.homeManagerModules.claude-code;

        claude-code = import ./modules;
      };

      # For testing: standalone home-manager configuration
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          # Provide the Claude Code binary as a standalone package
          claude-code =
            let
              version = "2.1.14";
              platform =
                if pkgs.stdenv.isDarwin then
                  (if pkgs.stdenv.isAarch64 then "darwin-arm64" else "darwin-x64")
                else
                  "linux-x64";
              sha256Map = {
                "linux-x64" = "2b31c53e861175a9e4ee8b94653be9fa193718c32b184cb47ad16ea4adc7a1ae";
                "darwin-x64" = "0000000000000000000000000000000000000000000000000000000000000000";
                "darwin-arm64" = "0000000000000000000000000000000000000000000000000000000000000000";
              };
              bucket = "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases";
            in
            pkgs.stdenv.mkDerivation {
              pname = "claude-code";
              inherit version;

              src = pkgs.fetchurl {
                url = "${bucket}/${version}/${platform}/claude";
                sha256 = sha256Map.${platform};
              };

              nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.isLinux [ pkgs.autoPatchelfHook ];
              buildInputs = pkgs.lib.optionals pkgs.stdenv.isLinux [ pkgs.stdenv.cc.cc.lib ];

              dontUnpack = true;
              dontStrip = true;

              installPhase = ''
                install -Dm755 $src $out/bin/claude
              '';
            };
        }
      );

      # Formatter for nix files
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-rfc-style);
    };
}
