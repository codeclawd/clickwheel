# Sourced by the SE scripts. Sets K (ssh options) and R (root@host).
# Default: the SE's home Wi-Fi address (SE_IP, default 192.168.1.189).
# SE_ROUTE=tailnet: its tailnet address (SE_TAILNET_IP), for when the SE is away from home (this Mac is
# a tailnet node, and the SE's ShieldsUp is off). HostKeyAlias keeps one known_hosts entry per phone.
K=(-i "${SE_KEY:-$HOME/.ssh/id_ed25519}" -o ConnectTimeout=10)
R="root@${SE_IP:-192.168.1.189}"
if [ "${SE_ROUTE:-}" = "tailnet" ]; then
  R="root@${SE_TAILNET_IP:?set SE_TAILNET_IP to the SE tailnet address}"
  K+=(-o HostKeyAlias=192.168.1.189)
fi
