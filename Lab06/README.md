# Інкапсуляція HTTP і DNS

Три ізольовані простори і дві Ethernet-пари.

| Простір | Інтерфейс | Адреса |
|---|---|---|
| sn6client | cl6 | 10.35.62.20/24 через DHCP |
| sn6gate | lan6 | 10.35.62.1/24 |
| sn6gate | wan6 | 198.18.61.1/30 |
| sn6origin | sv6 | 198.18.61.2/30 |

Увімкнути IPv4 forwarding лише на sn6gate. У FORWARD дозволити вихід lan6 → wan6 тільки до TCP/8062 та UDP/53 сервера і зворотні ESTABLISHED,RELATED. У POSTROUTING застосувати SNAT 10.35.62.0/24 через wan6 до 198.18.61.1. Підняти veth та lo. Перед прогоном cl6 не має IPv4-адреси.

`capture.sh` запускає dnsmasq для DHCP і локального DNS, dhcpcd, ping, браузер WebKitGTK, dig і аналіз PCAP. Потрібні привілеї для netns і tcpdump, а також GUI-акаунт `LAB06_GUI_USER` з доступом до власного `DISPLAY`. Таблиці кадрів і захоплення збережені поряд.
