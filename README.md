# Nix purposes

`lib.purposes` resolves named purposes into option requirements and a NixOS module.
Each rule lists requirements, assumptions, or the names of other rules.

## Try the library

Run the [remote access example](examples/remote-access.nix) from this directory with Nix flakes enabled.

```sh
nix eval --impure --json --expr '
  let
    flake = builtins.getFlake "path:${toString ./.}";
    plan = import ./examples/remote-access.nix { inherit (flake.lib) purposes; };
  in
  { inherit (plan) requirements assumptions; }
'
```

The plan enables SSH, adds TCP port 22 to the firewall's allowed ports, and records
client reachability as an assumption for you to verify.

## Use the plan in NixOS

Add the library to your flake inputs.

```nix
inputs.nix-purposes.url = "github:khimoo/nix-purposes";
```

Use `inputs.nix-purposes.lib.purposes` to build a plan as in the example.
Add `plan.module` to the `modules` list passed to `nixpkgs.lib.nixosSystem`.
The module defines the required options and checks their final values.
A conflicting override causes evaluation of the system build target to fail.

- `equals path value` requires an option to equal a value.
- `contains path value` requires a list option to include a value.
- `package pkg` requires a package in `environment.systemPackages`. Use a package
  from the target system's `pkgs`.
- `assume name` records a condition for you to verify.

Option paths are nonempty lists of attribute names. Values can be booleans,
integers, strings, packages, or finite lists of these values. The library compares
packages by output path. List equality includes order and repetitions.

```nix
let
  p = inputs.nix-purposes.lib.purposes;
  path = [ "fonts" "fontconfig" "defaultFonts" "monospace" ];
in
p.moduleFor [
  (p.equals path [ "PlemolJP" "Noto Sans Mono" ])
  (p.contains path "Noto Sans Mono")
]
```

Use `moduleFor` when the requirements have already been selected. An exact
list defines the option once. Every membership must occur in that list.
Distinct exact lists conflict. With membership alone the module contributes
the required items and allows other modules to add more. Assertions check
the final value after module merging.

`resolve { rules, purposes }` returns `selected`, the reachable rules, and
`requirements` and `assumptions`, both deduplicated. It rejects reachable
cycles, references to undefined rules, and empty rules.

Run the contract tests with `nix flake check path:.`.
