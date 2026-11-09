#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p evidence
jobs_to_end=()
stop() {
  local pid
  for pid in "${jobs_to_end[@]}"; do kill -INT "$pid" 2>/dev/null || true; done
  for pid in "${jobs_to_end[@]}"; do wait "$pid" 2>/dev/null || true; done
  jobs_to_end=()
}
trap stop EXIT
S=sn5sink
C=sn5send
receiver=198.18.50.2
port=5255
/usr/bin/iperf3 --version > evidence/version.txt
ip -n "$S" -br -4 addr > evidence/addresses.txt
ip -n "$C" -br -4 addr >> evidence/addresses.txt
for scenario in steady large small; do
  label="$scenario"
  case "$scenario" in
    steady) flags=(-t 30 -b 72M) ;;
    large) flags=(-u -t 7 -b 48M -l 65000) ;;
    small) flags=(-u -t 7 -b 48M -l 1000) ;;
  esac
  for pair in "$S:rx5" "$C:tx5"; do
    ns=${pair%:*}
    dev=${pair#*:}
    ip netns exec "$ns" tcpdump -Z root -i "$dev" -s 160 -c 350 -U -w "evidence/$label-$dev.pcap" 'ip proto 6 or ip proto 17' > "evidence/$label-$dev.stderr" 2>&1 &
    jobs_to_end+=("$!")
  done
  ip netns exec "$S" iperf3 -s -1 -B "$receiver" -p "$port" > "evidence/$label-server.txt" 2>&1 &
  server=$!
  jobs_to_end+=("$server")
  sleep 0.4
  ip netns exec "$C" sh -c 'echo "probe before traffic"; uname -sr' > "evidence/$label-console.txt"
  ip netns exec "$C" iperf3 -c "$receiver" -p "$port" -i 1 -J "${flags[@]}" > "evidence/$label-client.json" 2> "evidence/$label-client.stderr" &
  client=$!
  jobs_to_end+=("$client")
  sleep 1
  timeout 2 ip netns exec "$C" sh -c 'echo "probe during traffic"; id -u; cat /proc/loadavg' >> "evidence/$label-console.txt"
  ip netns exec "$C" nstat -as IpFragCreates IpReasmOKs > "evidence/$label-netstat.txt"
  wait "$client"
  wait "$server"
  stop
done
tshark -r evidence/steady-rx5.pcap -T fields -e frame.number -e tcp.flags -e tcp.len -Y 'tcp.port == 5255' 2>/dev/null | sed -n '1,3p' > evidence/handshake.tsv
tshark -r evidence/large-rx5.pcap -T fields -e frame.number -e ip.len -e ip.flags.mf -e ip.frag_offset -Y 'ip.flags.mf == 1 || ip.frag_offset > 0' 2>/dev/null > evidence/fragments.tsv
for label in large small; do
  tshark -o ip.defragment:false -r "evidence/$label-rx5.pcap" -T fields -e frame.number -e udp.length -Y 'udp.dstport == 5255' 2>/dev/null > "evidence/$label-udp.tsv"
done
python3 summarize.py
gnuplot trend.gp
