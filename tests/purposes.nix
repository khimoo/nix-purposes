{ purposes, pkgs }:
let
  inherit (pkgs) lib;
  p = purposes;
  ssh = [ "services" "openssh" "enable" ];
  ports = [ "networking" "firewall" "allowedTCPPorts" ];
  rules = {
    development = [
      "access"
      (p.package pkgs.git)
    ];
    sync = [
      "access"
      (p.package pkgs.git)
      (p.assume "sync endpoint is reachable")
      (p.assume "sync endpoint is reachable")
    ];
    access = [
      (p.equals ssh true)
      "sshPort"
    ];
    sshPort = [ (p.contains ports 22) ];
    web = [ (p.contains ports 443) ];
    unused = [ "unused" ];
  };
  resolve = purposes: p.resolve { inherit rules purposes; };
  combined = resolve [ "sync" "development" "sync" ];

  declarations = {
    options = {
      services.openssh.enable = lib.mkEnableOption "SSH";
      networking.firewall.allowedTCPPorts = lib.mkOption {
        type = lib.types.listOf lib.types.port;
        default = [ ];
      };
      environment.systemPackages = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
      };
      assertions = lib.mkOption {
        type = lib.types.listOf (
          lib.types.submodule {
            options = {
              assertion = lib.mkOption { type = lib.types.bool; };
              message = lib.mkOption { type = lib.types.str; };
            };
          }
        );
        default = [ ];
      };
    };
  };
  evaluate =
    plan: extra:
    (lib.evalModules {
      modules = [ declarations plan.module extra ];
    }).config;
  config = evaluate combined { networking.firewall.allowedTCPPorts = [ 443 ]; };
  webOnly = evaluate (resolve [ "web" ]) { };
  assertionFailures =
    extra: lib.count (a: !a.assertion) (evaluate combined extra).assertions;
  rejects = plan: !(builtins.tryEval (builtins.deepSeq plan.requirements true)).success;
  rejectsRules = rules: rejects (p.resolve { inherit rules; purposes = [ "a" ]; });

  failures = lib.runTests {
    testTransitiveSelection = {
      expr = builtins.attrNames combined.selected;
      expected = [ "access" "development" "sshPort" "sync" ];
    };
    testDeduplicatedRequirements = {
      expr = builtins.length combined.requirements;
      expected = 3;
    };
    testDeduplicatedAssumptions = {
      expr = [ combined.assumptions (resolve [ "development" ]).assumptions ];
      expected = [ [ "sync endpoint is reachable" ] [ ] ];
    };
    testEmptySelection = {
      expr = (resolve [ ]).requirements;
      expected = [ ];
    };
    testModuleDefinitions = {
      expr = {
        enabled = config.services.openssh.enable;
        ports = lib.sort builtins.lessThan config.networking.firewall.allowedTCPPorts;
        packages = map (package: package.outPath) config.environment.systemPackages;
        assertions = map (a: a.assertion) config.assertions;
      };
      expected = {
        enabled = true;
        ports = [ 22 443 ];
        packages = [ pkgs.git.outPath ];
        assertions = [ true true true ];
      };
    };
    testRemovingPurposesRemovesDefinitions = {
      expr = {
        enabled = webOnly.services.openssh.enable;
        ports = webOnly.networking.firewall.allowedTCPPorts;
        packages = webOnly.environment.systemPackages;
      };
      expected = {
        enabled = false;
        ports = [ 443 ];
        packages = [ ];
      };
    };
    testOverridesAreCheckedAgainstFinalValues = {
      expr = map assertionFailures [
        { services.openssh.enable = lib.mkForce false; }
        { networking.firewall.allowedTCPPorts = lib.mkForce [ 443 ]; }
        { environment.systemPackages = lib.mkForce [ pkgs.hello ]; }
        { networking.firewall.allowedTCPPorts = lib.mkForce [ 22 443 ]; }
      ];
      expected = [ 1 1 1 0 ];
    };
    testInvalidRuleGraphs = {
      expr = map rejectsRules [
        { }
        { a = [ ]; }
        { a = [ "missing" ]; }
        { a = [ "a" ]; }
        { a = [ "b" ]; b = [ "a" ]; }
      ];
      expected = [ true true true true true ];
    };
    testInvalidRequirements = {
      expr = map (atom: rejectsRules { a = [ atom ]; }) [
        (p.equals [ ] true)
        (p.contains [ "networking" "" ] 22)
        (p.equals ssh [ true ])
        (p.assume "")
      ];
      expected = [ true true true true ];
    };
  };
in
assert lib.assertMsg (failures == [ ]) (lib.generators.toPretty { } failures);
pkgs.runCommand "purposes-tests" { } "touch $out"
