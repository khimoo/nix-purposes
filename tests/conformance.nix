{ cases }:
let
  flake = builtins.getFlake (toString ../.);
  inherit (flake.inputs.nixpkgs) lib;
  p = flake.lib.purposes;
  examples = builtins.fromJSON (builtins.readFile cases);
  term =
    t:
    if builtins.isString t then
      t
    else if t ? set then
      p.equals [ "p" ] t.set
    else if t ? member then
      p.contains [ "p" ] t.member
    else
      p.assume t.assume;
  unordered = xs: builtins.sort builtins.lessThan (map builtins.toJSON xs);
  check =
    example:
    let
      plan = p.resolve {
        rules = builtins.mapAttrs (_: map term) example.rules;
        purposes = example.roots;
      };
      config =
        (lib.evalModules {
          modules = [
            plan.module
            {
              options.p = lib.mkOption { type = lib.types.raw; };
              options.assertions = lib.mkOption { type = lib.types.listOf lib.types.attrs; };
            }
          ];
        }).config;
      want = example.expect;
    in
    if want.conflict or false then
      !(builtins.tryEval (builtins.deepSeq config.p true)).success
    else
      builtins.all (a: a.assertion) config.assertions
      && unordered plan.assumptions == unordered (want.assumptions or [ ])
      && (if want ? set then config.p == want.set else unordered config.p == unordered want.members);
  failures = map (e: e.name) (builtins.filter (e: !check e) examples);
in
assert examples != [ ];
if failures == [ ] then
  builtins.length examples
else
  throw "Failed conformance cases: ${lib.concatStringsSep ", " failures}"
