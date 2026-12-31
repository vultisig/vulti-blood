#!/usr/bin/env python3
# start.py c|ab|relay PUBLIC-KEY-FILE   prints a rented machine's first-start file: the desk's (c), or that of one it reaches (ab, or relay with TCP 3300 to 3500 and 8443 open too, with
# the desk's own ssh key and address: start.py ab KEY-FILE ADDRESS). Nothing in it is secret.
import base64, os, sys
here = os.path.dirname(os.path.abspath(__file__)); kind, key = sys.argv[1], open(sys.argv[2]).read().strip()
def wall(more): return "table inet wall { chain in { type filter hook input priority 0; policy drop; ct state established,related accept; iif lo accept; meta l4proto { icmp, ipv6-icmp } accept; udp dport 1024-65535 accept; " + more + " }; }\n"
def file(path, text, mode="0644"): return f"- {{path: {path}, permissions: '{mode}', encoding: b64, content: {base64.b64encode(text.encode()).decode()}}}\n"
common = "chage -d $(date +%F) -M 99999 -E -1 -I -1 root; passwd -l root; nft -f /etc/wall.nft; sysctl -w net.core.rmem_max=8388608 net.core.wmem_max=8388608"
if kind == "c":
    files = file("/etc/wall.nft", wall("tcp dport { 80, 443, 3300-3500, 8443 } accept;")) + file("/srv/rig/server.py", open(here + "/server.py").read()) + file("/srv/rig/signers/coordinator.pem", key + "\n") \
        + file("/etc/systemd/system/rig.service", "[Service]\nExecStart=/usr/bin/python3 /srv/rig/server.py\nRestart=always\nEnvironment=HOME=/root\n[Install]\nWantedBy=multi-user.target\n") \
        + file("/srv/rig/begin", "ip=$(curl -s http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address)\nprintf '%s {\\n reverse_proxy 127.0.0.1:8000\\n}\\n' \"$(echo $ip | tr . -).sslip.io\" > /etc/caddy/Caddyfile\n[ -f /root/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N '' -C rig -f /root/.ssh/id_ed25519\nsystemctl daemon-reload; systemctl enable --now rig; systemctl restart caddy\n")
    more, run = "caddy, ", "bash /srv/rig/begin"
else:
    files = file("/etc/wall.nft", wall(f"ip saddr {sys.argv[3]} tcp dport 22 accept;" + (" tcp dport { 3300-3500, 8443 } accept;" if kind == "relay" else ""))); more, run = "", "mkdir -p /root/.ssh; echo '" + key + "' >> /root/.ssh/authorized_keys; chmod 600 /root/.ssh/authorized_keys"
print("#cloud-config\nssh_pwauth: false\npackage_update: true\npackages: [" + more + "nftables, iproute2, iperf3, tcpdump, xvfb, python3]\nwrite_files:\n" + files + "runcmd:\n- [bash, -c, \"" + (common + "; " + run).replace("\\", "\\\\").replace('"', '\\"') + "\"]")
