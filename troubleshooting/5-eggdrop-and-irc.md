# Eggdrop: Build, Secure and Troubleshoot

For Eggdrop 1.10.2 with Tcl 8.6. In the examples the bot's account is `eggdrop`, the bot is `MyBot`, its config is `mybot.conf`, you are `Owner`, and the channel is `#yourchannel`. Replace them with your own.

## 1. Build and install

Debian 13's own package is older than 1.10.2, so build it. Build as an ordinary user, never as root.

### Debian and Ubuntu

```
sudo apt install build-essential tcl-dev libssl-dev zlib1g-dev openssl ca-certificates wget
wget https://ftp.eggheads.org/pub/eggdrop/source/1.10/eggdrop-1.10.2.tar.gz
sha256sum eggdrop-1.10.2.tar.gz
```

The sum must be the one published with the release:

```
d6646b630879e1acd9b053ffa12f46667f907145f29af1df0f82749ef3032a94
```

```
tar xzf eggdrop-1.10.2.tar.gz && cd eggdrop-1.10.2
CFLAGS="-O2 -g -fstack-protector-strong -D_FORTIFY_SOURCE=3 -Wformat -Wformat-security" LDFLAGS="-Wl,-z,relro,-z,now" ./configure
make config
make
make install DEST=~/eggdrop
```

- The `CFLAGS` and `LDFLAGS` are optional hardening. Don't add `-pie`: it breaks the loading of modules.
- `configure` must report TLS as found. If it doesn't, `libssl-dev` is missing. Never pass `--disable-tls`.
- `make sslcert DEST=~/eggdrop` makes a new key and certificate. Run it on a new machine only, and never copy a key from another one.

### FreeBSD and GhostBSD (as root)

```
pkg install gmake tcl86 tcltls tcl-sqlite3 tcllib ca_root_nss unzip
pw useradd -n eggdrop -m -s /bin/sh -c "Eggdrop bots"
```

Then build as `eggdrop` with `gmake` in place of `make`. If Tcl isn't found:

```
./configure --with-tcllib=/usr/local/lib/libtcl86.so --with-tclinc=/usr/local/include/tcl8.6/tcl.h
```

A bot compiled on Linux doesn't run on BSD. Copy only configs, scripts and data.

### openSUSE and OpenIndiana

- **openSUSE Leap:** `zypper install tcl sqlite3-tcl tcllib`. There is no official `tcltls` package for Leap, so build it from core.tcl-lang.org/tcltls (needs `tcl-devel` and `openssl-devel`).
- **OpenIndiana:** use `gmake` and install `file/gnu-coreutils`, `runtime/tcl-8` and `crypto/ca-certificates`. Look up the compiler, OpenSSL, `tls` and `sqlite` packages with `pkg search -r WORD`, because their names change.

### Update or go back

- `make install` keeps the old program as `oeggdrop` and the old modules in `modules.old`. It doesn't touch your config or an existing `scripts/` folder. Make a copy first anyway: `cp -a ~/eggdrop ~/eggdrop.backup`
- A new program needs `.restart` or a stop and start. `.rehash` only loads configs and scripts.
- To go back:

```
cd ~/eggdrop
mv eggdrop eggdrop.new && mv oeggdrop eggdrop
rm -rf modules && mv modules.old modules
```

## 2. What the scripts need

| Need | Debian | FreeBSD | openSUSE Leap | Used by |
|---|---|---|---|---|
| Tcl 8.6 | `tcl8.6` | `tcl86` | `tcl` | Every script |
| HTTPS (`tls`) | `tcl-tls` | `tcltls` | Build it | talkbot, whocom, convert, linkcheck |
| `sqlite3` for Tcl | `libsqlite3-tcl` | `tcl-sqlite3` | `sqlite3-tcl` | mafia, fishing (they refuse to load without it) |
| `json` | `tcllib` | `tcllib` | `tcllib` | talkbot, talkbot_cost, whocom |
| Certificates | `ca-certificates` | `ca_root_nss` | `ca-certificates` | Every HTTPS script |
| `unzip` | `unzip` | `unzip` | `unzip` | scripts that unpack files |
| `lspci` (optional) | `pciutils` | `pciutils` | `pciutils` | sysinfo, for the graphics card |

Everything on Debian in one go, and marked so that `apt autoremove` never takes it away:

```
sudo apt install tcl8.6 tcl-tls tcllib libsqlite3-tcl ca-certificates unzip pciutils
sudo apt-mark manual tcl8.6 tcl-tls tcllib libsqlite3-tcl
```

Check that Tcl finds them:

```
echo 'puts [package require tls]; puts [package require sqlite3]; puts [package require json]' | tclsh8.6
```

- Stay on Tcl 8.6. Eggdrop 1.10 also builds with Tcl 9, but extensions built for 8 don't work with 9.
- Load the main script, not its `_data.tcl` file.
- `sysinfo` and `mem` read Linux's `/proc`, so they show less on BSD.
- On BSD, set the certificate path in `talkbot` and `convert` to `/etc/ssl/cert.pem` or `/usr/local/share/certs/ca-root-nss.crt`.

## 3. First start

1. `cp eggdrop-basic.conf mybot.conf` and read the file from top to bottom.
2. Set the nick, the owner, the server and the file names. For an encrypted server: `server add irc.example.net +6697`
3. Start it once with `./eggdrop -m mybot.conf`. This makes the user file.
4. On IRC: `/msg MyBot hello`, then `/msg MyBot pass <password>`.
5. From then on: `./eggdrop mybot.conf`

To start it after a reboot, use `./scripts/autobotchk mybot.conf -systemd`, `crontab`, or the service in section 5.

## 4. Safe settings

- Connect with TLS, and set `ssl-verify-server 1` once it works on one bot.
- `set require-p 1`, `set open-telnets 0`, `set protect-telnet 1`, `set dcc-sanitycheck 1`, `set stealth-telnets 1`.
- Keep the partyline on this computer only: `listen 127.0.0.1 +7371 all`. The `+` asks for TLS.
- Give every owner a strong password and a narrow hostmask. Remove old users and hosts.
- Only load scripts you have read. Every script runs with all the rights of the bot.
- Files with passwords, keys or users (`*.conf`, `*.user`, `*.key`, scripts with a password in them) get mode 600. The bot's folders get 700.
- Never publish `.conf`, `.user`, `.chan`, `eggdrop.key`, key files, logs or the `data` folder.

### One broken script shouldn't stop the bot

With plain `source`, an error in any script ends the whole bot with "CONFIG FILE NOT LOADED". Put this near the top of the config, and write `load_script scripts/name.tcl` instead of `source`:

```
proc load_script {f} {
    if {[catch {uplevel #0 [list source $f]} err]} {
        putlog "*** NOT FULLY LOADED: $f: $err"
    }
}
```

## 5. Keep the bot apart from your desktop

Run the bot under its own account, without `sudo` and without your files. Then a hole in a script can't reach your browser or e-mail, and the other way round.

### systemd service (Debian, openSUSE)

Put the bot in `/var/lib/eggdrop`, and this in `/etc/systemd/system/eggdrop-bot.service`:

```
[Unit]
Description=Eggdrop IRC bot
After=network-online.target
Wants=network-online.target

[Service]
User=eggdrop
Group=eggdrop
StateDirectory=eggdrop
WorkingDirectory=/var/lib/eggdrop
ExecStart=/var/lib/eggdrop/eggdrop -n mybot.conf
Restart=on-failure
UMask=0077
NoNewPrivileges=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectSystem=strict
ProtectHome=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
RestrictNamespaces=yes
LockPersonality=yes
CapabilityBoundingSet=
SystemCallFilter=@system-service
SystemCallErrorNumber=EPERM

[Install]
WantedBy=multi-user.target
```

```
sudo systemctl daemon-reload
sudo systemctl enable --now eggdrop-bot
```

### Limit what the bot can reach

The bot only needs DNS, HTTPS and IRC over TLS. In nftables, with the number from `id -u eggdrop` in place of 1001:

```
chain output {
    type filter hook output priority 0; policy accept;
    oif lo accept
    meta skuid 1001 ct state established,related accept
    meta skuid 1001 udp dport 53 accept
    meta skuid 1001 tcp dport { 53, 443, 6697 } accept
    meta skuid 1001 counter drop
}
```

The same for `pf` on BSD (not tested):

```
pass out on $ext_if proto { tcp udp } all user != eggdrop
pass out on $ext_if proto { tcp udp } to port 53 user eggdrop
pass out on $ext_if proto tcp to port { 443 6697 } user eggdrop
```

On BSD, a jail for each bot is the strongest separation.

## 6. An AI bot

- **Key:** keep it in a file of its own with mode 600, never in a script you share. Set a monthly spending limit at the provider. If the key ever shows up in a log, a chat or an upload, revoke it and make a new one.
- **No tools:** the model gets no shell, no files and no bot commands. Never pass its answer to `eval`, `exec`, `uplevel` or `subst`.
- **Clean every answer** before it is sent. A line break in it could smuggle in an IRC command:

```
proc ai_clean {s} {
    regsub -all {[\x00-\x1f\x7f]} $s { } s
    regsub -all {\s+} $s { } s
    return [string range [string trim $s] 0 399]
}
```

- **No secrets in the prompt.** "Don't reveal your instructions" protects nothing.
- **Limit requests** per person, per channel and per day.
- **Picture links:** only fetch `https` from public addresses, with a size limit, and refuse local addresses, disguised ones such as `0177.0.0.1` included.
- **Another provider:** any service that is compatible with OpenAI's interface works by changing `endpoint` and `model` in talkbot, for example OpenRouter. Ollama on your own computer uses plain `http`, which talkbot doesn't accept without a small change.

## 7. Through a VPN

Eggdrop has no VPN support of its own. The most reliable way is a WireGuard tunnel that only the bot's account uses. Scripts ignore the bot's `vhost4` setting when they fetch web pages, so binding the address alone isn't enough.

Get a WireGuard file from your VPN provider and save it as `/etc/wireguard/botvpn.conf` with mode 600. In `[Interface]`, remove the `DNS` line and add:

```
Table = off
PostUp = ip route add default dev %i table 51820
PostUp = ip rule add uidrange $(id -u eggdrop)-$(id -u eggdrop) table 51820
PreDown = ip rule del uidrange $(id -u eggdrop)-$(id -u eggdrop) table 51820
PreDown = ip route del default dev %i table 51820
```

In `[Peer]`, add `PersistentKeepalive = 25`. Then add a stop, so that the bot never falls back to your real address. It covers IPv6 too:

```
sudo nft add table inet botvpn
sudo nft add chain inet botvpn out '{ type filter hook output priority 0; }'
sudo nft add rule inet botvpn out meta skuid eggdrop oifname != { "botvpn", "lo" } drop
```

Put these rules in `/etc/nftables.conf` so they survive a reboot. Then start the tunnel:

```
sudo systemctl enable --now wg-quick@botvpn
```

Set `vhost4` in the bot's config to the `Address` from the WireGuard file, and add `After=` and `Requires=wg-quick@botvpn.service` to the bot's service.

**Test it:** `sudo -u eggdrop curl -s https://ifconfig.me` must show the VPN's address. Stop the tunnel and try again: now it must fail.

| Problem | Cause |
|---|---|
| No handshake in `sudo wg show` | Wrong endpoint, wrong clock, or UDP is blocked. Try another server. |
| The network refuses the bot | Many networks block VPN addresses or want SASL. Read their rules. |
| A name isn't found | Look-ups go through the system's resolver. Fix DNS, or use the server's address. |
| The bot never connects after a reboot | The stop is active but the tunnel isn't up. Check the order of the services. |
| Your real address shows in `/whois` | The `ip rule` or `vhost4` isn't in effect. |

Other ways: a network namespace (nothing can get past it), `route-nopull` with OpenVPN and the same `ip rule`, or `route-to` with `user eggdrop` in `pf`.

## 8. Troubleshooting

### Telnet and DCC chat don't work

- `listen 127.0.0.1 ...` only accepts connections from the bot's own computer. From elsewhere, use an SSH tunnel instead of opening the port.
- A new `listen` line may need a restart, `.rehash` isn't always enough. Then look: `ss -tlnp | grep eggdrop`
- Put the address on the `listen` line itself. A setting `listen-addr`, as older notes have it, isn't documented.
- You need the `+p` flag and a password.
- `/ctcp MyBot CHAT`: the bot offers its public address. This fails when the port listens on 127.0.0.1 only.
- `/dcc chat MyBot`: the bot connects to you. This fails behind a router without a forwarded port, and with passive DCC, which Eggdrop doesn't support.
- With `ctcp-mode 1`, only users with `+o` get an answer to CTCP CHAT.

### The bot doesn't know you

The log shows `hand='*'`: your current host fits no user record. This is nearly always the hostmask, not the channel or the flags.

```
.whois Owner
.match *!*@*.example.net
.+host Owner *!?ident@your.host.example.net
.save
```

- `?ident` fits both `~ident` and `ident`.
- Phone networks change host names often. A wildcard such as `*!*ident@*.carrier.example` lasts longer, but it is weaker, so keep a strong password.
- Never use `*!*@host` when several bots share one address.
- For `.tcl` and `.set`, the flag `+n` isn't enough: the name must also be in `set owner`.

### "matches nearly everyone -- give a specific host"

talkbot refuses masks whose host part is only wildcards, such as `*name*!*@*`, because they would give that user's rights to the whole network. Use the real host from `/whois`, or ban the person in the channel. Don't loosen the check.

### Damaged data files

When a script can't read its data, it puts the file aside with the ending `.damaged` and says so in the log. Stop the bot, compare the two files and put the good one back.

### Memory

Each `.restart` keeps 3 to 4 MB more. That comes from Eggdrop itself. A full stop and start clears it.

## 9. Check links and texts in a channel

`linkcheck.tcl` looks up every posted link in malware and phishing lists. It never opens the link, so "not on the blocklists" doesn't mean safe. `textcheck.tcl` warns about scam phrases, harmful commands and hidden characters, and works offline.

```
.chanset #yourchannel +linkcheck
.chanset #yourchannel +textcheck
```

Use one bot per channel, or every bot answers. Quad9, Cloudflare and OpenPhish work without a key. Others need a free one, saved with `(umask 077; cat > ~/eggdrop/FILE)`, then paste, Enter and Ctrl+D:

| List | File | Key from |
|---|---|---|
| URLhaus, ThreatFox | `linkcheck.key` | auth.abuse.ch |
| Google Safe Browsing | `linkcheck-google.key` | Google Cloud Console |
| VirusTotal (4 checks a minute, 500 a day) | `linkcheck-virustotal.key` | virustotal.com, profile menu |

Google and VirusTotal see the full link. Quad9 and Cloudflare only see the domain.

## 10. Lessons for writing scripts

These are the kinds of mistakes that turned up in a review of 72 scripts:

- A timer that renews itself on its last line stops for good after one error. Renew it first, then do the work inside `catch`.
- Bind on every load, not only the first time. Eggdrop never doubles an identical bind.
- Write data to a temporary file and rename it. Never save over a file that could not be read.
- Limit every public command per host, not per nick: a nick is changed in a second.
- `string is integer` says no to numbers above 4,294,967,295, so a script may reset a large amount to 0. Use `string is entier` for money and points.
- An operator of one channel must not be able to change a setting for all channels.
- Look up names and web pages in the background, or the whole bot waits.
- Log the cause of an error, but never passwords, keys, e-mail addresses or phone numbers.

## 11. KVIrc and HexChat

- **Block DCC from everyone in KVIrc:** Settings > Registered Users > Add, mask `*!*@*`, then tick DCC on the Ignore tab. Give trusted people an entry of their own.
- **Or only stop automatic accepting:** Settings > Configure KVIrc > DCC, and untick every "Automatically accept".
- **Load a KVIrc script again**, for example after an update:

```
/parse /usr/share/kvirc/5.2/opkit/opkit.kvs
/parse ~/.config/KVIrc/link-warning.kvs
```

- **KVIrc's AppArmor profile:** first look for a week whether it would have blocked anything:

```
sudo journalctl -k --since "7 days ago" | grep 'apparmor="ALLOWED"' | grep kvirc
```

If nothing shows up after normal use, switch blocking on with `sudo aa-enforce /etc/apparmor.d/kvirc`. If something stops working, `sudo aa-complain /etc/apparmor.d/kvirc` goes back to logging only. Both come with `apparmor-utils`.

- **Programs you built yourself**, such as a hardened HexChat or KVIrc, get no security updates from Debian. Build them again when a new version comes out.

## 12. Your own IRC server: UnrealIRCd and Anope

Current versions in December 2026: UnrealIRCd 6.2.7.1 and Anope 2.0.21. Both close serious security holes, so don't stay on older ones. Anope 2.1 is the test version. All names here are examples: `irc.example.org`, `services.example.org`.

### Install the server

As root, install the tools and create a user without special rights. The package names are Debian's:

```
sudo apt install build-essential pkg-config cmake gdb libssl-dev libpcre2-dev libargon2-dev libsodium-dev libc-ares-dev libcurl4-openssl-dev
sudo adduser --disabled-password ircd
sudo -iu ircd
```

Download the file and its signature from unrealircd.org, check it, and build it as `ircd`:

```
tar xzf unrealircd-<version>.tar.gz
cd unrealircd-<version>
./Config
make
make install
cd ~/unrealircd
cp conf/examples/example.conf conf/unrealircd.conf
```

### Settings to change

Keep the example file and change only these parts. Many guides on the web show old settings that version 6 refuses.

| Part | What to enter |
|---|---|
| `me` | Name of your server, a short text, and a number such as `001` |
| `admin` | A contact address that you want to be public |
| `oper` | Your operator name, `mask` with your own address, and a password hash from `./unrealircd mkpasswd` |
| `listen` | 6697 with `options { tls; }`. Leave 6667 out if everyone uses TLS. |
| `set` | Network name, server name, services name |
| `cloak-keys` | Three long keys from `./unrealircd gencloak`. Keep them secret. |
| `kline-address` | Where banned people can write to |

The example already limits connections per address, slows down floods, and refuses addresses that DroneBL and EFnet RBL list. A separate fail2ban rule isn't needed.

```
./unrealircd configtest
./unrealircd start
./unrealircd rehash
```

### Certificate

```
sudo certbot certonly --standalone -d irc.example.org
```

Copy it for the server after every renewal. `/etc/letsencrypt/renewal-hooks/deploy/ircd.sh`, made executable with `chmod 755`:

```
#!/bin/bash
set -e
src=/etc/letsencrypt/live/irc.example.org
dst=/home/ircd/unrealircd/conf/tls
install -o ircd -g ircd -m 644 "$src/fullchain.pem" "$dst/server.cert.pem"
install -o ircd -g ircd -m 600 "$src/privkey.pem" "$dst/server.key.pem"
su - ircd -c '/home/ircd/unrealircd/unrealircd reloadtls'
```

### Services with Anope

Build it as `ircd` with `./Config`, `make` and `make install`, then copy `conf/example.conf` to `conf/services.conf`. In `unrealircd.conf`, add:

```
listen {
    ip 127.0.0.1;
    port 7000;
    options { serversonly; }
}
link services.example.org {
    incoming { mask 127.0.0.1; }
    password "<long-random-password>";
    class servers;
}
ulines { services.example.org; }
```

In `services.conf`:

- `define` > `services.host`: `services.example.org`
- `uplink`: host `127.0.0.1`, port `7000`, the same password
- The protocol module: `unreal4`
- Turn on `enc_bcrypt` and put it before `enc_sha256`
- `oper`: your registered nick, type `Services Root`, `require_oper = yes`

Start it with `~/services/bin/anoperc start`, or from the folder you chose. Then register your nick with `/msg NickServ REGISTER`.

### Run it

| Problem | What to do |
|---|---|
| Server doesn't start | `./unrealircd configtest`, then look into `logs/ircd.log` |
| Services don't connect | Is the server running? Same password and name on both sides? Is the name in `ulines`? |
| TLS refused | Does `ircd` own the certificate files? Is 6697 open in the firewall? |
| One person floods | `/gline *@192.0.2.10 1d :reason`, or `/zline` to refuse the connection |
| Spam with the same text | `/spamfilter`, see the UnrealIRCd documentation |

- Open only 6697 in the firewall. Port 7000 stays on 127.0.0.1.
- Copy `anope/data/anope.db` and the two settings files every night.
- After an update, run `./unrealircd configtest` before you restart.
