{
  description = "slang-mcp SystemVerilog analysis server";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/94c3211b0ee8ba969a3f12eb4aff8ba0f72971dd";
  inputs.lizard = {
    url = "github:terryyin/lizard/1.26.0";
    flake = false;
  };

  outputs =
    { nixpkgs, lizard, ... }:
    let
      forSystems = nixpkgs.lib.genAttrs [ "aarch64-darwin" "x86_64-linux" ];
      builds = forSystems (
        system:
        import ./nix/build.nix {
          pkgs = import nixpkgs { inherit system; };
          lizardSource = lizard;
        }
      );
    in
    {
      packages = forSystems (system: {
        default = builds.${system}.package;
      });
      devShells = forSystems (system: {
        default = builds.${system}.devShell;
      });
      checks = forSystems (system: builds.${system}.checks);
    };
}
