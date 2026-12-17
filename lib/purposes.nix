{ lib }:
let
  identity =
    value:
    if lib.isDerivation value then
      [
        "output"
        value.outPath
      ]
    else if
      builtins.elem (builtins.typeOf value) [
        "bool"
        "int"
        "string"
      ]
    then
      [
        (builtins.typeOf value)
        value
      ]
    else
      throw "purposes: expected a boolean, integer, string or package";

  requirement =
    kind: path: value:
    assert lib.assertMsg (
      builtins.isList path && path != [ ] && builtins.all (p: builtins.isString p && p != "") path
    ) "purposes: expected a nonempty option path";
    {
      inherit kind path value;
    };

  key =
    atom:
    assert lib.assertMsg (builtins.elem atom.kind [
      "assume"
      "equals"
      "contains"
    ]) "purposes: unknown requirement kind";
    # Only the lookup key drops store references. The module receives the original value.
    builtins.unsafeDiscardStringContext (
      builtins.toJSON (
        if atom.kind == "assume" then
          [
            "assume"
            atom.name
          ]
        else
          [
            atom.kind
            atom.path
            (identity atom.value)
          ]
      )
    );

  resolve =
    { rules, purposes }:
    let
      visit =
        stack: seen: name:
        if builtins.hasAttr name seen then
          seen
        else if builtins.elem name stack then
          throw "purposes: cycle in ${lib.concatStringsSep " -> " (stack ++ [ name ])}"
        else
          let
            terms = rules.${name} or (throw "purposes: undefined rule '${name}'");
            deps = builtins.filter builtins.isString terms;
            next = builtins.foldl' (visit (stack ++ [ name ])) seen deps;
          in
          assert lib.assertMsg (
            builtins.isList terms && terms != [ ]
          ) "purposes: empty or invalid rule '${name}'";
          next // { ${name} = terms; };

      selected = builtins.foldl' (visit [ ]) { } purposes;
      terms = lib.concatLists (builtins.attrValues selected);
      leaves = builtins.filter (term: !builtins.isString term) terms;
      atoms = builtins.attrValues (builtins.listToAttrs (map (a: lib.nameValuePair (key a) a) leaves));
      requirements = builtins.filter (a: a.kind != "assume") atoms;
      assumptions = map (a: a.name) (builtins.filter (a: a.kind == "assume") atoms);

      module =
        { config, ... }:
        let
          emit = r: lib.setAttrByPath r.path (if r.kind == "contains" then [ r.value ] else r.value);
          check =
            r:
            let
              actual = lib.getAttrFromPath r.path config;
              matches = v: identity v == identity r.value;
            in
            {
              assertion = if r.kind == "contains" then builtins.any matches actual else matches actual;
              message = "purposes: ${lib.showOption r.path} failed ${r.kind}";
            };
        in
        {
          config = lib.mkMerge ((map emit requirements) ++ [ { assertions = map check requirements; } ]);
        };
    in
    {
      inherit
        module
        requirements
        assumptions
        selected
        ;
    };
in
{
  inherit resolve;
  equals = requirement "equals";
  contains = requirement "contains";
  package = requirement "contains" [
    "environment"
    "systemPackages"
  ];
  assume =
    name:
    assert builtins.isString name && name != "";
    {
      kind = "assume";
      inherit name;
    };
}
