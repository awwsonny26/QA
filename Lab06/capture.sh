#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# The GUI user and display are provided by the caller.
: "${LAB06_GUI_USER:?set the account for the browser window}"
: "${DISPLAY:?set the current X11 display}"
mkdir -p evidence/www
cp page.html evidence/www/
pc=sn6client
gw=sn6gate
wan=sn6origin
origin=198.18.61.2
pcaps=()
services=()
finish_capture() {
  local pid
  for pid in "${pcaps[@]}"; do kill -INT "$pid" 2>/dev/null || true; done
  for pid in "${pcaps[@]}"; do wait "$pid" 2>/dev/null || true; done
  pcaps=()
}
stop() {
  finish_capture
  local pid
  for pid in "${services[@]}"; do kill -TERM "$pid" 2>/dev/null || true; done
  for pid in "${services[@]}"; do wait "$pid" 2>/dev/null || true; done
}
trap stop EXIT
for dev in lan6 wan6; do
  ip netns exec "$gw" tcpdump -Z root --immediate-mode -U -i "$dev" -s 0 -w "evidence/$dev.pcap" 'arp or ip' > "evidence/$dev-tcpdump.log" 2>&1 &
  pcaps+=("$!")
done
ip netns exec "$gw" dnsmasq --user=root --keep-in-foreground --conf-file=/dev/null --port=0 --interface=lan6 --bind-interfaces --dhcp-authoritative --dhcp-range=10.35.62.20,10.35.62.20,255.255.255.0,10m --dhcp-option=3,10.35.62.1 --dhcp-leasefile="$PWD/evidence/lab06.leases" --log-dhcp --log-facility=- > evidence/dhcp-server.log 2>&1 &
services+=("$!")
ip netns exec "$wan" dnsmasq --user=root --keep-in-foreground --conf-file=/dev/null --no-hosts --no-resolv --bind-interfaces --listen-address="$origin" --local-ttl=45 --address=/inventory.qa.test/192.0.2.69 --log-queries --log-facility=- > evidence/dns-server.log 2>&1 &
services+=("$!")
ip netns exec "$wan" runuser -u "$LAB06_GUI_USER" -- python3 -u -m http.server 8062 --bind "$origin" --directory evidence/www > evidence/http-server.log 2>&1 &
services+=("$!")
sleep 0.5
for pid in "${pcaps[@]}" "${services[@]}"; do kill -0 "$pid"; done
ip netns exec "$pc" dhcpcd -4 -1 -d -t 12 -c /bin/true -f /dev/null cl6 > evidence/dhcp-client.log 2>&1
ip -n "$pc" -br -4 addr > evidence/client-address.txt
ip -n "$pc" route > evidence/client-route.txt
grep -q '10.35.62.20/24' evidence/client-address.txt
grep -q 'default via 10.35.62.1' evidence/client-route.txt
ip netns exec "$gw" ping -I lan6 -c 2 -W 1 10.35.62.20 > evidence/gateway-ping.txt
ip -n "$pc" neigh flush dev cl6
browser_uid=$(id -u "$LAB06_GUI_USER")
export XDG_RUNTIME_DIR="/run/user/$browser_uid"
export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
browser_home=$(getent passwd "$LAB06_GUI_USER" | cut -d: -f6)
browser_cmd=(runuser -u "$LAB06_GUI_USER" --preserve-environment -- env HOME="$browser_home" python3 browser.py "http://$origin:8062/page.html")
ip netns exec "$pc" "${browser_cmd[@]}" > evidence/browser.log 2>&1 &
browser=$!
services+=("$browser")
for i in {1..30}; do
  grep -q 'GET /page.html HTTP/.* 200' evidence/http-server.log && break
  kill -0 "$browser"
  sleep 0.35
done
grep -q 'GET /page.html HTTP/.* 200' evidence/http-server.log
ip netns exec "$pc" dig +notcp +tries=1 +timeout=2 "@$origin" inventory.qa.test A > evidence/dns-query.txt
grep -q '192\.0\.2\.69' evidence/dns-query.txt
ip netns exec "$gw" iptables -t nat -vnL POSTROUTING > evidence/nat-counters.txt
sleep 1.8
finish_capture
for dev in lan6 wan6; do
  pcap="evidence/$dev.pcap"
  tshark -r "$pcap" -d tcp.port==8062,http -T fields -E header=y -E separator=/t -E occurrence=f -e frame.number -e eth.src -e eth.dst -e ip.src -e ip.dst -e tcp.srcport -e tcp.dstport -e tcp.flags -e udp.srcport -e udp.dstport -e dhcp.option.dhcp -e arp.opcode -e icmp.type -e http.request.method -e http.response.code -e dns.id -e dns.flags.response -e dns.qry.name -e dns.a > "evidence/$dev-frames.tsv" 2>> evidence/tshark.log
  for expr in 'tcp.flags.syn == 1' 'http.request.method == "GET"' 'http.response.code == 200' 'dns.flags.response == 0' 'dns.flags.response == 1 && dns.a == 192.0.2.69'; do
    hit=$(tshark -r "$pcap" -d tcp.port==8062,http -Y "$expr" -T fields -e frame.number 2>> evidence/tshark.log)
    test -n "$hit"
    printf '%s\t%s\t%s\n' "$dev" "$expr" "$hit"
  done
done > evidence/verified.tsv
for m in 1 2 3 5; do
  test -n "$(tshark -r evidence/lan6.pcap -Y "dhcp.option.dhcp == $m" -T fields -e frame.number 2>> evidence/tshark.log)"
done
for expr in 'arp.opcode == 1' 'arp.opcode == 2' 'icmp.type == 8' 'icmp.type == 0'; do
  test -n "$(tshark -r evidence/lan6.pcap -Y "$expr" -T fields -e frame.number 2>> evidence/tshark.log)"
done
cat evidence/verified.tsv
