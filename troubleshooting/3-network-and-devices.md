# Network and Devices

Router, DNS, VPN, blocklists, cameras, TV, Android and IPv6. Addresses such as 192.168.1.50 and names such as `example.com` are examples. Menu names are those of a TP-Link Archer BE3600 (also sold as BE230). Other routers have the same settings under similar names, and firmware updates move them around.

## 1. The ten things that matter most

1. Automatic updates on every computer, phone, browser and router.
2. A password manager, and a different password for every account.
3. Two-step sign-in, best with a passkey or security key. Start with your e-mail, because it can reset everything else.
4. Backups: three copies, on two kinds of storage, one of them not connected. Try to restore one.
5. A firewall that refuses everything coming in. A home computer needs no open port.
6. On the router: remote management, UPnP, WPS, DMZ and port forwards off.
7. Cameras, TVs and smart devices on their own network.
8. A normal account for daily work, not an administrator.
9. Call back on a number you know before you send money, a password or a code. Voices and faces can be faked. A family code word helps.
10. AI helpers get only the access they need. Web pages and documents they read can contain hidden orders.

AI makes attacks faster and better written, but it doesn't change which defenses work. Automatic attackers take the easy targets: open services, reused passwords, old devices and keys left on GitHub.

### Signs that something is wrong

Unknown devices in the router's list, changed router settings, devices that restart by themselves, sign-in messages you didn't cause, or a letter from your provider.

**What to do:** disconnect the device, change passwords from a clean one, scan it, look through the router's settings, and reset it to factory state if you're in doubt.

## 2. Router

Open `http://tplinkwifi.net` or `http://192.168.0.1`. Save a backup first: Advanced > System > Backup & Restore.

| Setting | Set it to | Where |
|---|---|---|
| Firmware | Newest, automatic updates on | Advanced > System > Firmware Update |
| Admin password | 16 characters or more, used nowhere else | Advanced > System > Administration |
| Remote management | Off | Advanced > System > Administration |
| TP-Link ID (cloud, Tether app) | Two-step sign-in on, or unbind it if you don't need it | Advanced > TP-Link ID |
| Wi-Fi security | WPA3, or WPA2/WPA3 mixed for old devices | Wireless |
| WPS | Off | Advanced > Wireless > WPS |
| Network name | Nothing about you, your address or the router | Wireless |
| UPnP, DMZ, port forwards | Off, list empty | Advanced > NAT Forwarding |
| Dynamic DNS, VPN server | Off if you don't use them | Advanced > Network, VPN Server |
| SPI firewall, flood protection | On | Advanced > Security > Firewall |
| IPv6 firewall rules | None that you didn't add | Advanced > IPv6 |
| IoT network and guest network | On, without access to the main network | Wireless |

- Every month: look for new firmware and look through the list of devices.
- After every firmware update: check that UPnP, WPS and remote management are still off.
- When the maker stops updates, replace the router.
- HomeShield's network scan and simple parental controls are free. Web protection and intrusion prevention cost money, and they send data to TP-Link. A filtering DNS (section 3) does much of the same for free.
- Never "hack back" when you see probes in the log. The addresses are often faked or belong to other victims, and it is against the law. Let the firewall drop them silently. Report a stubborn one at abuseipdb.com.

### Double NAT and CGNAT

Compare the router's Internet address with the one that `curl -4 ifconfig.me` shows.

| Router's Internet address | Meaning |
|---|---|
| 192.168.x.x, 10.x.x.x, 172.16.x.x to 172.31.x.x | Another router sits in front of yours (double NAT), as in many apartment buildings |
| 100.64.x.x to 100.127.x.x | CGNAT: your provider shares one address among many customers |
| The same as `ifconfig.me` shows | Your own public address |

- Browsing, streaming and calls work normally with both. Only game hosting, servers and access from outside have trouble.
- In a shared building, keep the router in **Router mode**. Access Point mode removes one NAT, but then the neighbors share a network with your devices.
- For games, try IPv6 first. If it isn't enough, turn UPnP on and reserve an address for the console.
- To reach home from outside, use Tailscale, ZeroTier or WireGuard. Don't open ports.
- The real fix is a public address from the provider (section 5).

## 3. DNS

Whoever answers your DNS questions sees every site name you look up. Use a provider that encrypts and filters.

| Provider | Addresses | Name for encrypted DNS | Notes |
|---|---|---|---|
| Quad9 | 9.9.9.9, 149.112.112.112 | dns.quad9.net | Blocks known malware, doesn't store your address |
| Cloudflare | 1.1.1.1, 1.0.0.1 | one.one.one.one | Fast. 1.1.1.2 also blocks malware, 1.1.1.3 malware and adult sites |
| Mullvad | 194.242.2.2 | dns.mullvad.net | Encrypted only, no records |
| AdGuard | 94.140.14.14, 94.140.15.15 | dns.adguard-dns.com | Blocks ads and trackers |

- **Router:** DNS Privacy "DoH", mode "Default", servers `https://dns.quad9.net/dns-query` and `https://dns11.quad9.net/dns-query`. Use "Ultra Secure" only after it has worked for a few days, because then nothing loads when the DNS server is down.
- **Android:** Settings > Network > Private DNS > `dns.quad9.net`
- **Browsers:** "Secure DNS" or "DNS over HTTPS" in the privacy settings.
- **Test:** open on.quad9.net or 1.1.1.1/help.

The provider can still see which addresses you connect to. Only a VPN hides that, and then the VPN company sees it.

## 4. VPN for the whole house

A VPN hides your traffic from your provider. It doesn't make you anonymous and it doesn't stop malware. Choose one with a known owner, audited no-logs rules and no ads. Proton VPN also has a free plan that works in a router; its countries are limited and it allows one connection.

1. Get a **WireGuard** file for "Router" on the VPN company's website. It contains a private key, so treat it like a password.
2. Remove IPv6 addresses and the `MTU` line. The router accepts only `PrivateKey`, `Address`, `DNS`, `PublicKey`, `PresharedKey`, `AllowedIPs` and `Endpoint`.
3. Advanced > VPN Client: turn it on, Add, WireGuard, choose the file, Save, and switch it on.
4. Under Device List, add the devices that should use it. New devices must be added later by hand.
5. Test on one of them at ipleak.net: address and DNS must belong to the VPN.
6. Delete the downloaded file.

| Problem | What to do |
|---|---|
| Stays at "Connecting" | Get a new file or choose another server |
| File refused | Remove IPv6 and MTU lines. An OpenVPN file must be one file under 20 KB. |
| Connected, but no Internet | The same key is in use on another device |
| A device isn't protected | It isn't in the list, or it uses a random MAC address |
| A bank or streaming site refuses you | Take that device off the list |

Avoid PPTP, which is broken, and "free VPN" apps without a company behind them.

## 5. Your address is on a blocklist

### Find out why

1. Get your public address: `curl -4 ifconfig.me`
2. Look it up: mxtoolbox.com/blacklists.aspx, multirbl.valli.org, check.spamhaus.org, and for IRC dronebl.org/lookup.
3. Check whether you share it (CGNAT, section 2).

| What you find | What it means |
|---|---|
| Spamhaus PBL, or "dynamic" or "residential" | Normal for a home connection. It only says that you shouldn't run a mail server there. |
| Spamhaus XBL or CSS, DroneBL, Barracuda | Something sent spam or attacks: your device, another customer on the same address, or the one who had it before |
| Spamhaus SBL, UCEPROTECT level 2 or 3 | Only the provider can fix it |

### If the address is only yours

1. Fix the cause first, or it comes back. Update the router, scan the computers, and look closely at cameras, cheap TV boxes and other small devices. `ss -tnp | grep ':25 '` shows programs that send mail.
2. Then ask for removal, once per list. Never pay for "express" removal.

| List | Goes away by itself | Removal |
|---|---|---|
| Spamhaus XBL/CSS | Often, when it stops | check.spamhaus.org |
| Barracuda | Not reliably | barracudacentral.org/rbl/removal-request |
| SpamCop | After 24 to 48 hours | Not needed |
| UCEPROTECT level 1 | After 7 days | Not needed |
| DroneBL | No | dronebl.org |
| Abusix | No | lookup.abusix.com |
| SpamRATS | No | spamrats.com |
| PSBL | Yes | psbl.org |
| Blocklist.de | Yes | blocklist.de |
| Microsoft 365 | No | sender.office.com |
| Gmail, Yahoo | Slowly, with good behavior | postmaster.google.com, senders.yahooinc.com |
| Cisco Talos | Slowly | talosintelligence.com |
| Proofpoint | No | ipcheck.proofpoint.com |
| SURBL, URIBL (domains) | No | surbl.org/surbl-analysis, admin.uribl.com |

SORBS closed in June 2024. A bounce that names it means the other server is out of date.

### If you share it (CGNAT)

Removal doesn't last, because the next customer gets it listed again. You need another address:

- **Ask the provider for your own public IPv4 address.** Ask for "CGNAT opt-out" or "public IP", the price, IPv6, and a ticket number. If the first person doesn't know the word, ask for the network team. Follow up in writing.
- **Or use a small rented server** with a clean address for the bot, the mail or the website. Test its address on the lists above before you decide.

> "My public address is on a blocklist and I'm being blocked. My own devices are clean. I think I share this address with other customers. Can you give me my own public IPv4 address? What does it cost, and what is my ticket number?"

### Send only one program through a rented server

WireGuard works through CGNAT, because the home side opens the connection. On the server, `/etc/wireguard/wg0.conf`:

```
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = <server-private-key>

[Peer]
PublicKey = <home-public-key>
AllowedIPs = 10.8.0.2/32
```

The server also needs `net.ipv4.ip_forward=1` and a masquerade rule for `10.8.0.0/24` in its firewall. At home:

```
[Interface]
Address = 10.8.0.2/24
PrivateKey = <home-private-key>
Table = off

[Peer]
PublicKey = <server-public-key>
Endpoint = vps.example.com:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
```

`Table = off` leaves your normal connection alone. Then send one user's traffic through it, for example the user `botuser`:

```
sudo ip route add default dev wg0 table 100
sudo ip rule add uidrange $(id -u botuser)-$(id -u botuser) table 100
```

For a single program, `ssh -N -D 1080 user@vps.example.com` is simpler. Set `127.0.0.1:1080` as SOCKS proxy in the program.

### Find an infected device at home

```
nmap -sn 192.168.1.0/24
sudo ss -tupn
```

Compare the first list with the router's list of devices. Then watch the DNS log of the router or a Pi-hole for strange names, and unplug devices one by one until the traffic stops. Scan only your own network, never the provider's.

## 6. Keep a device off the Internet, or on a network of its own

### At home yes, Internet no

- **Best: in the router.** Access Control or Parental Controls > block the device. Reserve its address, so that the rule always fits.
- **On the computer itself**, with ufw (your own network in place of the example):

```
sudo ufw default deny outgoing
sudo ufw allow out to 192.168.1.0/24
sudo ufw allow in from 192.168.1.0/24
sudo ufw enable
```

Block IPv6 too. Test it: `ping 9.9.9.9` must fail, and a device at home must answer.

### Cameras

The aim: you can reach the camera, the camera can't reach your computers, and nobody can reach it from outside.

| From | To | Rule |
|---|---|---|
| Main network | Camera network | Allow |
| Camera network | Main network | Block |
| Camera network | Router: DNS and time | Allow |
| Camera network | Internet | Block, or only the maker's update servers |
| Internet | Camera network | Block |

- Turn off UPnP and "P2P" or cloud access in the camera and the recorder. They open a way in even without port forwards.
- Change the standard password. Turn off Telnet, FTP and what you don't use.
- Install firmware by hand from the maker's website, or open the block for a short time.
- Watch from outside only through a VPN.
- For a camera that never needs the Internet, choose one with RTSP or ONVIF and a recorder at home.

### Roku Indoor Camera SE (CS1000X)

This camera works only through Roku's cloud. If you block the Internet, it stops working. So let it out, but nowhere else:

1. Put it on the IoT network, or on the guest network without access to the main one: 2.4 GHz, WPA2 or WPA2/WPA3 mixed.
2. No port forward, no UPnP, not in the VPN list.
3. Protect the Roku account. In 2024, about 591,000 accounts were opened with passwords stolen elsewhere. Use a password of its own and two-step sign-in, and protect the e-mail account behind it.
4. Look through the shared users. Lock your phone.
5. Check the firmware. It must be newer than 3.0.2.4679, which had serious holes (CVE-2023-6322, -6323 and -6324). If updates stop, replace the camera.
6. Don't point it at bedrooms, screens or neighbors. Turn it off by schedule when you're at home.
7. Before you give it away: remove it in the app, reset it, and take the memory card out.

## 7. Roku TV

| What | Where | Set to |
|---|---|---|
| Watching what you watch (ACR) | Settings > Privacy > Smart TV Experience | "Use info from TV inputs" off |
| Ads | Settings > Privacy > Advertising | Limit ad tracking, reset the identifier |
| Selling your data | Settings > Privacy > Privacy Choices | Do not sell or share |
| Microphone | Settings > Privacy > Microphone | Never allow, or Prompt |
| Control by phones | Settings > System > Advanced system settings > Control by mobile apps | Limited or Disabled |
| Screen mirroring | Settings > System > Screen mirroring | Prompt or Never allow |
| Updates | Settings > System > System update | Check now |
| Purchases | my.roku.com > PIN preference | PIN for all purchases |

- Put the TV on the IoT or guest network. If you only use an antenna or cable box, don't connect it at all.
- Roku never charges for activation. Such messages are fraud.
- Before you sell it: factory reset, then remove it from your account.

## 8. Android tablet or phone

Menu names differ from maker to maker. The search box in Settings finds them.

### Do these first

1. Install all system and app updates and turn on automatic updates.
2. Lock the screen with a password or a PIN of at least 8 digits, after one minute or less. Patterns leave traces on the glass.
3. Google account: passkey, security key or authenticator app instead of SMS. Keep the backup codes on paper.
4. Turn on Find My Device and try it once. You can't turn it on after a theft.
5. Install only from the Play Store, with Play Protect on. Remove or disable what you don't use.
6. Settings > Privacy > Permission Manager: camera, microphone, location, contacts and SMS only where they are needed. Location "While using the app".
7. Settings > Privacy > Ads: delete the advertising ID.
8. Private DNS: `dns.quad9.net`
9. Developer options and USB debugging off. An unlocked screen plus USB debugging gives away everything.
10. A password manager, and Firefox with uBlock Origin.

### Later

- On foreign Wi-Fi, use a trusted VPN with "Always-on" and "Block connections without VPN". Turn off automatic connection to public networks.
- Turn Bluetooth and NFC off when you don't need them.
- Encrypt a memory card, or keep nothing private on it.
- For children use Family Link, for visitors the guest account.
- Write down the IMEI.
- **Signs of an infection:** the battery empties fast, it is warm without use, there are unknown apps, or ads on the home screen. Save your files, reset it, and don't restore the apps from a backup.
- **Before you sell it:** remove your Google account, then reset it.
- When the maker stops the security updates, replace it. You find the date under Settings > About.

### Stop blocked callers from leaving voicemail

Blocking a number on the phone doesn't stop voicemail, because voicemail sits with your provider.

- Ask the provider whether blocked numbers can still leave a message. Verizon Call Filter, T-Mobile Scam Shield and AT&T ActiveArmor block in the network.
- YouMail replaces the provider's voicemail and tells blocked callers that the number is out of service.
- Google Voice does the same for calls to its own number.

## 9. IPv6 at home

With IPv6 every device has a public address. That is normal. The firewalls of the router and the computer protect it, not the NAT.

- `sudo ufw status verbose` must say "active" and "deny (incoming)". Look for "ALLOW IN" lines with "(v6)" that you don't know.
- Printers, cameras and TVs have public addresses too, and weaker protection. Put them on the guest network.

### Test whether the router blocks it

1. On the computer: `ip -6 addr show scope global | grep temporary` shows its address.
2. Watch the firewall: `sudo journalctl -kf | grep DPT=8080`
3. Turn off Wi-Fi on a phone and open `http://[ADDRESS]:8080`, with the brackets and without `/64`. The page never loads.
4. No new line on the computer means the connection was stopped before it got there. Good.
5. Turn the phone's Wi-Fi on and open it again. Now "UFW BLOCK" must appear, which shows that the log works.

If a line appears in step 3, the router lets IPv6 through. Update its firmware, move weak devices to another network, and look for its IPv6 firewall.

### Your address and privacy

Debian with NetworkManager uses a temporary address for outgoing connections and changes it about once a day. The first half belongs to your home and stays the same for longer. To change it more often, here every 6 hours:

```
nmcli connection modify "Wired connection 1" ipv6.temp-preferred-lifetime 21600
nmcli connection up "Wired connection 1"
```

The second command interrupts the network for a few seconds. The value 0 goes back to normal. A program that is already connected, such as an IRC client, keeps the old address until it reconnects.

### Somebody has your address

An address alone is not a way in. They would need an open port or an unknown hole. They can flood your connection, and nothing at home stops that. Tricks are the bigger danger: links, files, false sign-in pages, and pages that ask you to "paste this command to prove you're human". Never do that.

If you only looked at a bad site, close it. If you typed a password, change it on the real site. If you ran something, disconnect the computer and get help before you use it again.

## 10. Look for yourself: nmap and Wireshark

Only scan and record networks you own or may test in writing. Hosting companies often forbid scans.

### nmap: which ports are open?

`sudo apt install nmap` (BSD: `pkg install nmap`)

| You want | Command |
|---|---|
| All devices at home | `nmap -sn 192.168.1.0/24` |
| Open ports of one device | `nmap 192.168.1.50` |
| All ports, with program versions | `sudo nmap -sV -p- 192.168.1.50` |
| Common UDP ports (slow) | `sudo nmap -sU --top-ports 100 192.168.1.50` |
| A device that doesn't answer ping | `nmap -Pn 192.168.1.50` |
| IPv6 | `nmap -6 ADDRESS` |
| Certificate and its end date | `nmap --script ssl-cert -p 443 example.com` |
| Weak encryption | `nmap --script ssl-enum-ciphers -p 443 example.com` |
| Save, and compare later | `sudo nmap -sV -oA scan 192.168.1.50`, then `ndiff old.xml new.xml` |

**open:** a program answers. **closed:** reachable, but nothing answers. **filtered:** a firewall swallows the question.

Scan your server from **outside**, for example from a phone's hotspot. From inside you don't see what the firewall does. A database (3306, 5432) must never be open there. On the computer itself, `sudo ss -tulpn` (BSD: `sockstat -46l`) is faster.

Leave out the script groups `dos`, `exploit`, `brute` and `intrusive`. They can stop a service.

### Wireshark: what goes over the wire?

Debian: `sudo apt install wireshark`, answer **Yes** when it asks about other users, then `sudo usermod -aG wireshark $USER` and log in again. Missed the question: `sudo dpkg-reconfigure wireshark-common`.

FreeBSD and GhostBSD: `sudo pkg install wireshark`, then

```
sudo pw groupadd wireshark
sudo pw groupmod wireshark -m USER
```

In `/etc/devfs.rules`:

```
[localrules=10]
add path 'bpf*' mode 0660 group wireshark
```

Then `sudo sysrc devfs_system_ruleset=localrules`, `sudo service devfs restart`, and log in again.

Never start the window as root: it reads data from strangers, and mistakes in such programs are common.

There are two kinds of filters with different spelling:

| For | While recording | While looking |
|---|---|---|
| One address | `host 192.168.1.50` | `ip.addr == 192.168.1.50` |
| One port | `tcp port 443` | `tcp.port == 443` |
| Name lookups | `port 53` | `dns` |
| Without your SSH | `not port 22` | `!(tcp.port == 22)` |
| New connections | | `tcp.flags.syn == 1 && tcp.flags.ack == 0` |
| Lost packets | | `tcp.analysis.retransmission` |

```
tshark -D                                              # network cards
tshark -i eth0 -a duration:60 -w test.pcapng           # one minute
dumpcap -i eth0 -b filesize:51200 -b files:20 -w ring.pcapng    # the last 1 GB
ssh USER@SERVER "sudo tcpdump -i eth0 -U -s0 -w - not port 22" | wireshark -k -i -
```

- The last line needs `sudo` without a password question on the server, so use it only for a short test.
- Encrypted traffic from Firefox: quit it, start it with `SSLKEYLOGFILE=~/keys.log firefox`, and name that file under Edit > Preferences > Protocols > TLS. Delete it afterwards.
- Recordings contain passwords and private messages. Keep them in a folder with mode 700, never publish them, delete them after use.
