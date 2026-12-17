{ purposes }:
let
  inherit (purposes) assume contains equals;
in
purposes.resolve {
  purposes = [ "remote-access" ];
  rules = {
    remote-access = [
      "ssh"
      (assume "SSH clients can reach this system")
    ];
    ssh = [
      (equals [ "services" "openssh" "enable" ] true)
      (contains [ "networking" "firewall" "allowedTCPPorts" ] 22)
    ];
  };
}
