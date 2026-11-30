"""Create the single UPF tunnel used by the Phase 1 lab."""

import argparse
import ipaddress
import subprocess

parser = argparse.ArgumentParser()
parser.add_argument("--ip_range", required=True, type=ipaddress.IPv4Network)
args = parser.parse_args()
gateway = next(args.ip_range.hosts())

subprocess.run(["ip", "tuntap", "add", "dev", "ogstun", "mode", "tun"], check=True)
subprocess.run(
    ["ip", "address", "add", f"{gateway}/{args.ip_range.prefixlen}", "dev", "ogstun"],
    check=True,
)
subprocess.run(["ip", "link", "set", "dev", "ogstun", "up"], check=True)
