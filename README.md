# Eggdrop Scripts, Poetry, Scanistry and LiveWorld RPG

Three projects, eight troubleshooting guides and a collection of poems in one place:

- **[Eggdrop scripts](#eggdrop-scripts):** channel protection, lookups, help systems, an AI chat bot and 21 channel games for Eggdrop IRC bots. For Debian, with notes for FreeBSD. Includes a sample .conf file.
- **[Scanistry](#scanistry):** network, antivirus and system protection for Debian 13. STILL IN TESTING PHASE.
- **[LiveWorld RPG](#liveworld-rpg):** an offline, single-player fantasy RPG for Debian.
- **[Troubleshooting guides](#troubleshooting-guides):** short guides for Debian, openSUSE, BSD, home networks, Eggdrop and more.
- **[Poems](#poems):** 219 poems by Sean Mullen, written over a lifetime. They are copyrighted and not under the GPL. No AI was used in the writing or typing them to the computer.

| Scanistry | LiveWorld RPG |
| --- | --- |
| ![Scanistry overview](pictures/scanistry-overview.png) | ![LiveWorld town](pictures/liveworld-town.png) |

## Manuals

| Manual | For |
| --- | --- |
| [Eggdrop script manuals (zip)](eggdrop/script%20manuals.zip) | Commands and settings of every script. Download it, unzip it and open `README.md` first. |
| [Scanistry user guide](scanistry/docs/USER-GUIDE.md) | Everyday use, and answers to questions |
| [Scanistry commands (Word)](scanistry/docs/Scanistry-Commands.docx) | Every Scanistry command |
| [Scanistry troubleshooting guide (Word)](scanistry/docs/Scanistry-Troubleshooting-Guide.docx) | When something goes wrong, and what every setting does |
| [LiveWorld player's guide](LiveWorld-1.0.43/PLAYER-GUIDE.md) | How to play, classes, spells, gear, dungeons and raids |
| [Troubleshooting guides](#troubleshooting-guides) | Computers, networks, BSD, IRC, buying a computer, and lawns |

## Folders

| Folder | Contents |
| --- | --- |
| `eggdrop/scripts/` | The Tcl scripts |
| `eggdrop/data.zip` | Settings, help files and the word list that some scripts need |
| `eggdrop/script manuals.zip` | One manual per script |
| `scanistry/` | Scanistry packages and guides, and the source as `source.zip` |
| `LiveWorld-1.0.43/` | LiveWorld package, source and guides |
| `troubleshooting/` | Eight guides, to read right here on GitHub, with settings files and a script |
| `poems/` | 219 poems, to read right here on GitHub. [Copyrighted, all rights reserved](#poems) |
| `pictures/` | Screenshots, made with invented data |

---

## Eggdrop scripts

[Eggdrop](https://www.eggheads.org) is an IRC bot. It includes and example .conf file that works with the data folder and a few other scripts. These scripts add features to it and don't run by themselves.

### What you need

- **Eggdrop 1.9 or newer.** The steps below use 1.10.2.
- **Tcl 8.6.**
- For some scripts, one of these packages:

| What | Debian package | FreeBSD package | Needed by |
| --- | --- | --- | --- |
| Tcl TLS | `tcl-tls` | `tcltls` | `talkbot`, `linkcheck`, `whocom`, `convert` (live exchange rates) |
| Tcl SQLite | `libsqlite3-tcl` | `tcl-sqlite3` | `mafia`, `fishing` |
| Tcllib | `tcllib` | `tcllib` | `talkbot`, `talkbot_cost` (optional) |
| Certificates | `ca-certificates` | `ca_root_nss` | Scripts that use HTTPS |
| Unzip | `unzip` | `unzip` | `melons_poems` |
| PCI tools | `pciutils` | `pciutils` | `sysinfo` (optional, shows the graphics card) |

### 1. Install Eggdrop

Run the bot as an ordinary user, never as root. Only the package commands need root.

**Debian.** Debian 13's own `eggdrop` package is 1.8.4, which is too old for some of these scripts. Install the packages, then build Eggdrop:

```bash
sudo apt install build-essential tcl tcl-dev openssl libssl-dev wget
```

```bash
sudo apt install tcl-tls libsqlite3-tcl tcllib ca-certificates unzip pciutils
```

**FreeBSD.** Run this as root, then build Eggdrop as your ordinary user:

```bash
pkg install tcl86 tcltls tcl-sqlite3 tcllib ca_root_nss unzip pciutils wget
```

**Build it, on both systems:**

```bash
wget https://ftp.eggheads.org/pub/eggdrop/source/1.10/eggdrop-1.10.2.tar.gz
```

```bash
tar zxvf eggdrop-1.10.2.tar.gz
```

```bash
cd eggdrop-1.10.2
```

```bash
./configure
```

```bash
make config
```

```bash
make
```

```bash
make install
```

This installs the bot in `~/eggdrop`. For another folder, use `make install DEST=~/mybot`.

If `./configure` can't find Tcl on FreeBSD, run it like this:

```bash
./configure --with-tclinc=/usr/local/include/tcl8.6/tcl.h --with-tcllib=/usr/local/lib/libtcl86.so
```

FreeBSD also has a ready-made package, `pkg install eggdrop`. It puts scripts in `/usr/local/share/eggdrop/scripts`, where an ordinary user can't write. These scripts save their data next to that folder, so a build in your own folder works better.

### 2. Configure and start the bot

1. Go to the bot's folder and copy the sample settings:

   ```bash
   cd ~/eggdrop
   ```

   ```bash
   cp eggdrop-basic.conf mybot.conf
   ```

2. Open `mybot.conf` in a text editor and read it from top to bottom. Change at least these:

   | Setting | What to put there |
   | --- | --- |
   | `set nick`, `set altnick` | The bot's name, and a second choice |
   | `set admin` | How to reach you. People on IRC can see it. |
   | `set owner` | Your own IRC nick |
   | `server add` | Your network, such as `server add irc.example.net +6697`. The `+` means an encrypted connection. |
   | `set net-type` | Your network's type, from the list in the file |
   | `set userfile`, `set chanfile` | File names for this bot |

   Delete the `die` lines. They are there to stop people who haven't read the file.

3. Start the bot for the first time. `-m` creates its user file:

   ```bash
   ./eggdrop -m mybot.conf
   ```

4. In your IRC client, tell the bot that you are its owner, then choose a password. Use a new one that you don't use anywhere else.

   ```
   /msg MyBot hello
   /msg MyBot pass <new password>
   ```

5. Open the partyline, the bot's control room, with `/dcc chat MyBot`. Log in, then add your channel:

   ```
   .+chan #yourchannel
   .save
   ```

After the first time, start it without `-m`:

```bash
./eggdrop mybot.conf
```

| On the partyline | What it does |
| --- | --- |
| `.help` | Lists the commands |
| `.rehash` | Loads the settings and scripts again |
| `.restart` | Restarts the bot |
| `.die` | Stops the bot |

### 3. Start it again after a reboot

Run one of these in the bot's folder. The first uses `crontab` and works on Debian and FreeBSD. The second is for systems with systemd, such as Debian.

```bash
./scripts/autobotchk mybot.conf
```

```bash
./scripts/autobotchk mybot.conf -systemd
```

### 4. Add the scripts

1. Download this repository with the green **Code** button and **Download ZIP**, then unzip it. The data and the manuals are zip files inside it. In the folder with this README, unzip them too:

   ```bash
   unzip eggdrop/data.zip -d eggdrop
   ```

   ```bash
   unzip "eggdrop/script manuals.zip" -d eggdrop
   ```

2. Copy the scripts and their data to the bot. **Keep `scripts` and `data` side by side.**

   ```bash
   cp -R eggdrop/scripts eggdrop/data ~/eggdrop/
   ```

   When you update later, copy only `scripts`, or you overwrite your settings in `data`. Changes you made inside a script are overwritten too, so note them first.

3. Read the script's manual in `eggdrop/script manuals/` and change its settings. Replace example channels such as `#yourchannel` with your own. For `mafia` and `uno`, the channel is in `data/mafia/Mafia.cfg` and `data/uno/uno.cfg`.
4. Add a line for each script you want to the end of `mybot.conf`:

   ```tcl
   source scripts/masterhelp.tcl
   source scripts/blackjack.tcl
   ```

5. Type `.rehash` on the partyline.

**On FreeBSD:** `sysinfo.tcl` and part of `mem.tcl` read Linux's `/proc`, so they show less there. If a script reports a certificate error, change its certificate setting to `/usr/local/share/certs/ca-root-nss.crt`. The scripts were not tested on FreeBSD.

### What each script needs

"Nothing extra" means Eggdrop and Tcl are enough. Each name links to the script. Its manual is in the [manuals zip](eggdrop/script%20manuals.zip).

#### Channel protection

| Script | What it does | Needs |
| --- | --- | --- |
| [antiflood](eggdrop/scripts/antiflood.tcl) | Kicks and bans flooders | Bot must be op |
| [guard](eggdrop/scripts/guard.tcl) | Bans people who are also in channels you list | Bot must be op |
| [restrict](eggdrop/scripts/restrict.tcl) | Sets +R for a while after a kick | Bot must be op; a network with mode +R |
| [shitlist](eggdrop/scripts/shitlist.tcl) | Bans listed hosts everywhere | Bot must be op |
| [textcheck](eggdrop/scripts/textcheck.tcl) | Warns about scams and harmful commands | Nothing extra |
| [linkcheck](eggdrop/scripts/linkcheck.tcl) | Checks links for malware and phishing | Tcl TLS, certificates; optional free abuse.ch key |
| [spychan](eggdrop/scripts/spychan.tcl) | Shows events from other channels | Linked bots, if you use more than one |

#### Information and tools

| Script | What it does | Needs |
| --- | --- | --- |
| [talkbot](eggdrop/scripts/talkbot.tcl), [talkbot_cost](eggdrop/scripts/talkbot_cost.tcl) | AI chat, pictures and cost tracking | Tcl TLS, certificates, your own OpenAI API key (paid) |
| [whocom](eggdrop/scripts/whocom.tcl) | Whois, domain and IP lookups | Tcl TLS, certificates |
| [convert](eggdrop/scripts/convert.tcl) | Units and currencies | Tcl TLS 1.7.16 or newer, or `curl`, for live rates |
| [sysinfo](eggdrop/scripts/sysinfo.tcl) | Shows the bot's computer | Linux; optional `pciutils` |
| [uptime](eggdrop/scripts/uptime.tcl) | Shows the bot's uptime | Nothing extra |
| [bseen](eggdrop/scripts/bseen.tcl) | When was someone last here? | Nothing extra |
| [melons_poems](eggdrop/scripts/melons_poems.tcl) | Posts poems from Word files | `unzip` and your own `.docx` files |

#### Help and bot control

| Script | What it does | Needs |
| --- | --- | --- |
| [debhelp](eggdrop/scripts/debhelp.tcl), [buntuhelp](eggdrop/scripts/buntuhelp.tcl), [archhelp](eggdrop/scripts/archhelp.tcl), [susehelp](eggdrop/scripts/susehelp.tcl), [linuxhelp](eggdrop/scripts/linuxhelp.tcl), [bsdhelp](eggdrop/scripts/bsdhelp.tcl), [winhelp](eggdrop/scripts/winhelp.tcl) | Help for operating systems | Its `_data.tcl` file (included) |
| [dalnet](eggdrop/scripts/dalnet.tcl), [sendnotice](eggdrop/scripts/sendnotice.tcl) | Help for DALnet's services | `data/dalnet/dalnet_help.db` (included) |
| [masterhelp](eggdrop/scripts/masterhelp.tcl) | One help menu for everything | Nothing extra |
| [com](eggdrop/scripts/com.tcl) | Restarts, reloads or stops the bot | Nothing extra |
| [nsf](eggdrop/scripts/nsf.tcl), [nst](eggdrop/scripts/nst.tcl) | Logs in to NickServ | The bot's own NickServ password |
| [mem](eggdrop/scripts/mem.tcl) | Shows memory use | Linux for the full report |
| [datadir](eggdrop/scripts/datadir.tcl) | Finds the `data` folder for the others | Loaded by the other scripts |
| [webtls](eggdrop/scripts/webtls.tcl) | Keeps the bot running while a web server is slow to answer | Loaded by `talkbot`, `whocom` and `convert`; keep it in `scripts` |
| [alltools](eggdrop/scripts/alltools.tcl) | Helper commands from Eggdrop | Nothing extra |

#### Games

| Script | Game | Help command | Needs |
| --- | --- | --- | --- |
| [baseball](eggdrop/scripts/baseball.tcl) | Baseball | `!baseballhelp` | Nothing extra |
| [battleship](eggdrop/scripts/battleship.tcl) | Battleship | `!bshiphelp` | Nothing extra |
| [blackjack](eggdrop/scripts/blackjack.tcl) | Blackjack | `!bjhelp` | Nothing extra |
| [BlackScrabble](eggdrop/scripts/BlackScrabble.tcl) | Word game | `!scrabblehelp` | `data/scrabble/Scrabble.db`, a word list (included) |
| [bowling](eggdrop/scripts/bowling.tcl) | Bowling | `!bowlhelp` | Nothing extra |
| [casino](eggdrop/scripts/casino.tcl) | Slots and cards | `!casinohelp` | Nothing extra |
| [clue](eggdrop/scripts/clue.tcl) | Clue / Cluedo | `!cluehelp` | Nothing extra |
| [cribbage](eggdrop/scripts/cribbage.tcl) | Cribbage | `!cribhelp` | Nothing extra |
| [Duck_Hunt](eggdrop/scripts/Duck_Hunt.tcl) | Duck hunting | `!duckhunthelp` | `scripts/duck_hunt/` and `Duck_Hunt.cfg` (included) |
| [fight](eggdrop/scripts/fight.tcl) | Fighting | `!fighthelp` | Nothing extra |
| [fishing](eggdrop/scripts/fishing.tcl) | Fishing | `!fishhelp` | Tcl SQLite |
| [golf](eggdrop/scripts/golf.tcl) | Golf | `!golfhelp` | Nothing extra |
| [homerunsmash](eggdrop/scripts/homerunsmash.tcl) | Home run contest | `!homerunhelp` | Nothing extra |
| [life](eggdrop/scripts/life.tcl) | The Game of Life | `!lifehelp` | Nothing extra |
| [mafia](eggdrop/scripts/mafia.tcl) | Crime game | `!mafiahelp` | Tcl SQLite and `Mafia.cfg` (included) |
| [mono](eggdrop/scripts/mono.tcl) | Monopoly | `!monohelp` | Nothing extra |
| [openrpg](eggdrop/scripts/openrpg.tcl) | Fantasy role-playing | `!openrpghelp` | Nothing extra |
| [poker](eggdrop/scripts/poker.tcl) | Texas Hold'em | `!pokerhelp` | Nothing extra |
| [risk](eggdrop/scripts/risk.tcl) | Risk | `!riskhelp` | Nothing extra |
| [StairsAndSlides](eggdrop/scripts/StairsAndSlides.tcl) | Snakes and Ladders | `!stairshelp` | Nothing extra |
| [uno](eggdrop/scripts/uno.tcl) | Uno | `!unocmds` | Nothing extra |

Load `linkcheck`, `textcheck` and `shitlist` in only one bot per channel, or every bot will answer.

**Never publish** your bot's `.conf`, `.user` or `.chan` files, `linkcheck.key`, or a script that has your password or API key in it. The same goes for what the scripts save in the bot's `data` folder, such as `bs_data`, player scores and talkbot's memory: it holds nicks, hosts and channel names.

---

## Scanistry

**Version 0.5-36, for Debian 13. --STILL IN TESTING PHASE--.** One program with one window. It protects the network, scans files, blocks bad websites and checks the system.

- Virus scans, real-time protection, ransomware protection and quarantine
- Firewall blocks, threat lists and network detection with Suricata
- System checks and reports

| | |
| --- | --- |
| ![Network](pictures/scanistry-network.png) | ![Antivirus](pictures/scanistry-antivirus.png) |
| ![Security](pictures/scanistry-security.png) | ![System monitor](pictures/scanistry-system-monitor.png) |

More pictures: [firewall blocks](pictures/scanistry-firewall-blocks.png), [incidents](pictures/scanistry-network-incidents.png), [detection settings](pictures/scanistry-detection-settings.png), [detections](pictures/scanistry-antivirus-detections.png), [quarantine](pictures/scanistry-quarantine.png), [protection settings](pictures/scanistry-protection-settings.png), [exploits](pictures/scanistry-exploits.png), [updates](pictures/scanistry-updates.png), [reports](pictures/scanistry-reports.png), [settings](pictures/scanistry-settings.png), [schedule](pictures/scanistry-schedule.png) and [help](pictures/scanistry-help.png).

Debian 12, Ubuntu 24.04 or newer and Linux Mint 22 have the packages it needs, but it is not tested there. Ubuntu 22.04 and Linux Mint 21 are too old.

### New since 0.5-3

- **You choose how often every scan and update runs (0.5-36)** in [System > Schedule](#spread-out-scans-and-updates-optional): every 6 or 12 hours, every day or once a week, threat lists and signatures also more often.
- **What you allow stays allowed (0.5-36).** A program marked "Not a threat", or of a kind set to "Ignore", could still be refused at every start. ClamAV no longer stops checking for up to a minute before it loads new signatures, and the false message "protection has stopped" is gone.
- **Training rests when the processor gets hot (0.5-35).** From 85 °C it stands still until the processor is down to 75 °C, and `scanistry-av-train run` in a terminal stays on one processor core too.
- **The antivirus self-test works again (0.5-34).** In 0.5-33 it reported `a test file written to /tmp was NOT caught within 15 s` on every computer. That was a false alarm: only the self-test's own file was left alone.
- **Updates are left alone (0.5-33).** What an update of Debian, Ubuntu or Linux Mint is putting together, their own package files, and Scanistry itself are only reported when a signature matches them, never moved or locked. A folder that only has such a name is treated like any other. This was tried on imitations of these updates, not yet on a real Ubuntu or Linux Mint.
- **Known security holes on Ubuntu and Linux Mint (0.5-33):** Scanistry points to Ubuntu Pro (`pro security-status`, `pro cves`), because `debsecan` only knows Debian.
- **A false alarm can no longer damage a kernel update (0.5-32).** On 30 December 2026 an extra ClamAV signature matched Debian's `libsystemd-shared` by mistake. If a kernel was updated at that moment, its start files were made without that library, and the computer may not start with the new kernel. Exact copies of Debian's files are now only reported. **If you find `libsystemd-shared` in Quarantine or Detections,** install this version and run `sudo update-initramfs -u -k all` before you restart.
- **AIDE is an extra (0.5-31).** Scanistry no longer installs it along. If you have it, it stays and works as before. To add it, press **Install AIDE** in **System > Changed Files**. Its check has a day and a time of its own in [System > Schedule](#spread-out-scans-and-updates-optional).
- **`apt-listbugs` is no longer recommended (0.5-31).** It can stop security updates without a word. If you installed it because Scanistry's Security Advice said so, remove it: `sudo apt purge apt-listbugs`.
- **Every scan and update can have a day and a time of your own (0.5-30)** in [System > Schedule](#spread-out-scans-and-updates-optional). A time you choose there no longer goes back to the old one (0.5-29).
- **Malware names are checked from the start (0.5-28).** Before, a program that looked up a listed name in the first 30 seconds after the computer started was not reported.
- **You choose when scans and updates start (0.5-27):** [System > Schedule](#spread-out-scans-and-updates-optional) can also spread them out, so that they don't all start around midnight.
- **ScanistryShield and PW Mgr are gone (0.5-27).** If you used them, read [this](#install) before you upgrade.
- **The kernel sensor no longer misses single events (0.5-26),** such as a program that becomes root.
- **Full scans read the whole disk (0.5-25).** In the versions before, a full scan checked no files at all and still looked clean. Quick scans, scans of chosen folders and real-time protection were not affected. **After the upgrade, run one full scan.**
- **Better detection models:** the one for Linux programs finds 98.4 % of newer malware, with 0.10 % false alarms. Scripts have a model of their own (92.9 %, with 0.09 %). The one for Windows programs finds 95.1 %, with about 5 false alarms in 1,000 clean programs, so it only reports.
- **Ransomware** is stopped wherever it writes the encrypted files, also when it renames everything first.
- **The firewall is up before the network** at every start. When another program empties it, its rules come back within about a minute.
- **The panel icon** is blue while everything is fine, orange when something needs a look, and red when something is critical or a virus was found.
- **Every table explains a row** on a double-click.
- **Installing over SSH** no longer locks you out, and an installation no longer hangs at "Restarting services".
- **Hundreds of corrections** from line-by-line scans of the code, and 13 from a review by OpenAI Codex.

More about the newest versions is in [scanistry/README.md](scanistry/README.md).

### What gets installed

These two packages are in `scanistry/debs/`:

| Package | Contents |
| --- | --- |
| `scanistry` | The window, the network and antivirus services, and the command-line tools |
| `scanistry-lite` | Empty. It replaces the older package of that name. |

`apt` adds what they need from Debian:

| Packages | Used for |
| --- | --- |
| `python3` (3.11 or newer), `python3-pyqt6`, `qt6-svg-plugins` | The program, its window and its icons |
| `nftables`, `iproute2`, `suricata` | Firewall and network detection |
| `clamav`, `clamav-daemon`, `clamav-freshclam` (1.0 or newer), `python3-yara` | Virus scanning |
| `apparmor`, `polkitd`, `pkexec` | Protection of its services, and asking for your password |
| `systemd`, `procps`, `logrotate`, `passwd`, `adduser`, `apt`, `ca-certificates`, `debian-archive-keyring`, `gpgv`, `xdg-utils` | Ordinary system tools, usually installed already |

`apt` normally adds these recommended ones too. Scanistry works without them, but the feature is missing:

| Packages | Used for |
| --- | --- |
| `suricata-update` | Newer detection rules for the network |
| `tcpdump`, `bubblewrap` | Recording traffic, and a sandbox for the Live Traffic page and for training |
| `lynis`, `rkhunter`, `debsecan` | System checks and known security holes (`debsecan`: Debian and LMDE only) |
| `clamdscan`, `upx-ucl` | ClamAV's scan command, and unpacking compressed programs |
| `ufw` | A simple firewall that Scanistry can work with |
| `needrestart`, `libpam-tmpdir` | Restarts updated services, and gives each user a private temporary folder |

The Live Traffic page also needs `tshark`, which `apt` does not add. Press **Set up Live Traffic** on that page to get it.

**System > Changed Files** needs AIDE (`aide` and `aide-common`), which `apt` does not add either. Press **Install AIDE** on that page.

Training your own detection models needs more packages, such as `python3-numpy`. The [user guide](scanistry/docs/USER-GUIDE.md) explains it.

### Install

**Coming from 0.5-26 or older?** ScanistryShield, the browser extension, and PW Mgr, the password manager, are no longer part of Scanistry.

- **Do you keep logins in PW Mgr?** Put them into another password manager before you upgrade. PW Mgr has no export, and only 0.5-26 or older can open its vault. Section 7 of the [troubleshooting guide](scanistry/docs/Scanistry-Troubleshooting-Guide.docx) shows how. The vault itself stays in your home folder.
- **ScanistryShield:** the upgrade takes it out of the browsers. Restart them afterwards. For ads and trackers, use an extension from your browser's own store, such as uBlock Origin.

The packages are not signed. Check them first, then install both together:

```bash
cd scanistry
```

```bash
sha256sum -c SHA256SUMS
```

```bash
sudo apt install ./debs/*.deb
```

After the first install, log out and in again once. An upgrade keeps your settings, keys and quarantine.

Then check that it works:

```bash
systemctl status scanistry-lite scanistry-av --no-pager
```

```bash
sudo scanistry-admin selftest
```

```bash
sudo scanistry-av-admin selftest
```

Both self-tests should end without a `FAIL` line. If one shows up, look it up in the [troubleshooting guide](scanistry/docs/Scanistry-Troubleshooting-Guide.docx).

### Run Scanistry

Open **Scanistry** from the applications menu, or type `scanistry`. The protection runs in the background, also when the window is closed. A panel icon starts when you log in.

| Command | What it does |
| --- | --- |
| `scanistry` | Opens the window |
| `scanistry-av` | Scans files |
| `sudo scanistry-admin` | Network commands |
| `sudo scanistry-av-admin` | Antivirus commands |

### Spread out scans and updates (optional)

Several of Scanistry's daily and weekly jobs are set for midnight, so some can run at the same time and slow the computer down. In Scanistry, open **System > Schedule** and press **Spread them out**. Each job then has a time of its own. You can also choose a day and a time for one job. With a day, it runs only on that day; **Every day** protects best. Only the times change, not what the jobs do.

![System > Schedule](pictures/scanistry-schedule.png)

The same in a terminal:

```bash
sudo scanistry-admin job-times spread
```

To see when each job starts:

```bash
sudo scanistry-admin job-times status
```

To go back to the normal times:

```bash
sudo scanistry-admin job-times standard
```

| Job | Normal time | Spread out |
| --- | --- | --- |
| Threat lists | Every 6 hours from 00:00, up to 20 minutes later | Every 6 hours from 00:05, up to 10 minutes later |
| Suricata's rules | 00:00, up to 1 hour later | 00:30, up to 10 minutes later |
| Look for system updates | 00:00, up to 4 hours later | 01:00, up to 10 minutes later |
| ClamAV program update | 00:00, up to 6 hours later | 01:40, up to 10 minutes later |
| Extra ClamAV signatures | Every 4 hours from 00:00, up to 20 minutes later | Every 4 hours from 02:35, up to 10 minutes later |
| Suricata program update | 00:00, up to 6 hours later | 03:10, up to 10 minutes later |
| Debian's own daily AIDE check | 01:50, up to 2 hours later | 04:15 |
| Weekly system audit | Monday 00:00, up to 6 hours later | Monday 07:30 |
| Weekly AIDE check | Tuesday 08:00, up to 20 minutes later | The same |
| Weekly antivirus checkup | Monday 00:00, up to 1 hour later | Thursday 07:30 |

- The scheduled virus scan keeps its time, 12:30, up to 30 minutes later.
- The threat lists are also updated 5 minutes after the computer starts, and the extra signatures after 15 minutes, unless you choose a day for them.
- If the computer was off at one of these times, that job runs soon after the next start. Several missed jobs can then still overlap.
- If you chose every 12 hours or once a week under **Updates > Update checks**, that choice stays in charge until you choose a time for **Looking for system updates** yourself.
- Both AIDE checks run only if AIDE is installed. **Show the AIDE check** selects Scanistry's weekly one. The daily one is Debian's own: you can change its time, but not its day. It is switched off when you make a baseline in Scanistry.
- Did you use the script `stagger-timers.sh` with an older version? You no longer need it. Scanistry takes over the times it set.

### Remove

```bash
sudo apt remove scanistry scanistry-lite
```

Your settings and quarantine stay. So does an old PW Mgr vault.

### Limits

No scanner catches everything. In the project's own test on 24 December 2026 (version 0.5-16), Scanistry's own checks caught 83 of 100 malware samples, or 93 of 100 with the abuse.ch list. Version 0.5-34 has not been measured.

Found a security hole? Please report it in private, as [SECURITY.md](SECURITY.md) explains.

---

## LiveWorld RPG

**Version 1.0.43.** Twenty zones and forty towns, shared with more than 600 computer-controlled adventurers. You need no internet connection to play.

| | |
| --- | --- |
| ![Choosing a class](pictures/liveworld-choose-class.png) | ![Bag and gear](pictures/liveworld-bag.png) |
| ![Dungeon](pictures/liveworld-dungeon.png) | ![Raid](pictures/liveworld-raid.png) |

More pictures: [a fight](pictures/liveworld-fight.png), [battleground](pictures/liveworld-battleground.png), [map](pictures/liveworld-map.png), [spells](pictures/liveworld-spells.png), [stats](pictures/liveworld-stats.png) and [choosing a dungeon](pictures/liveworld-dungeon-choice.png).

- Levels 1 to 100, and 12 classes with tank, healer and damage roles
- Dungeons and raids with computer-controlled party members
- Battlegrounds: Duel, Team Deathmatch, Capture the Flag and Domination
- Gathering, crafting, fishing, jewelry, mounts, pets and a market

### What gets installed

The game is one package. `apt` adds what it needs: `python3` (3.8 or newer), `python3-pygame` (2.0 or newer) and `python3-numpy`. It also recommends `x11-utils`.

### Install and play

```bash
cd LiveWorld-1.0.43
```

```bash
sha256sum -c SHA256SUMS-1.0.43.txt
```

```bash
sudo apt install ./liveworld-rpg_1.0.43_all.deb
```

Open it from the applications menu, or type `liveworld-rpg`. Press F1 in the game for help.

The [player's guide](LiveWorld-1.0.43/PLAYER-GUIDE.md) explains everything: how to play, classes, spells, gear, dungeons, raids and crafting. `LiveWorld-RPG-Guide.docx` is an older manual, written for version 1.0.41.

To remove it:

```bash
sudo apt remove liveworld-rpg
```

---

## Troubleshooting guides

Eight short guides, brought up to date in December 2026. Click one to read it here on GitHub. The same guides as Word files are in [word-files.zip](troubleshooting/word-files.zip).

| Guide | What it helps with |
| --- | --- |
| [PC troubleshooting](troubleshooting/1-pc-troubleshooting.md) | Freezes, slow USB copies, printers, BIOS updates, full memory, and log messages that look worse than they are |
| [Linux hardening and admin](troubleshooting/2-linux-hardening-and-admin.md) | Updates, firewall, SSH, kernel settings, AppArmor, backups and boot repair, for Debian 13 and openSUSE Leap 16 |
| [Network and devices](troubleshooting/3-network-and-devices.md) | Router, DNS, VPN, blocklists, cameras, Roku, Android, IPv6, nmap and Wireshark |
| [BSD](troubleshooting/4-bsd.md) | FreeBSD, GhostBSD and OpenBSD: updates, encryption, the pf firewall, jails and a desktop |
| [Eggdrop and IRC](troubleshooting/5-eggdrop-and-irc.md) | Building and securing a bot, connection problems, KVIrc, and your own IRC server |
| [Scanistry notes](troubleshooting/6-scanistry-notes.md) | Everyday commands, harmless messages and false alarms |
| [Buying a Linux computer](troubleshooting/7-buying-a-linux-computer.md) | Which makers deliver BIOS updates for Linux, current processors, and prices of 10 December 2026 |
| [Turf and pesticides](troubleshooting/8-turf-and-pesticides.md) | The Iowa pesticide applicator exam, and lawns in the south-eastern United States |

Two folders go with them:

- [`configs/`](troubleshooting/configs): kernel settings for Debian, an AppArmor profile for KVIrc, and `rc.conf` and `sysctl.conf` for a BSD desktop. Read the comments and change what doesn't fit your computer before you use one.
- [`files/`](troubleshooting/files): `sd-check.sh` looks for speech programs that pile up. It changes nothing unless you add `--fix`.

Make a backup first, change one thing at a time, and keep a way back. The commands in the BSD guide were not tested on a BSD computer. For pesticides, the label is the law.

---

## Poems

The [`poems/`](poems/) folder holds 219 poems that Sean Mullen has written over his life. Each one is a Markdown file (`.md`) of its own, named after its title. Click one to read it here on GitHub.

They come from both the dark side and the light:

- **Dark times:** depression, addiction, pain and loss
- **Faith:** prayers, surrender and asking for help
- **The lighter side:** love, family, nature and a few just for fun
- **Slams:** poems that talk back

Most of them rhyme. Some are hard to read, and some use strong language.

**Copyright © 1989-2026 Sean Mullen. All rights reserved.** Sean Mullen wrote these poems and still has the originals. They are not covered by this repository's GPL licence. You are welcome to read them here, but please don't copy, publish, change or sell them without written permission.

---

## Disclaimer

Everything here is provided "as is", without warranty, and you use it at your own risk. Scanistry can't guarantee that a computer is safe, AI answers can be wrong, and the money in the games isn't real. Please read the full [disclaimer](DISCLAIMER.md) before you use anything.

## Licences

Except for the [poems](#poems), the original work here is under the GNU General Public License, version 3 or later. See [LICENSE](LICENSE). Files by other people are listed in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

| Component | Licence |
| --- | --- |
| Scanistry | GPL-3.0-or-later |
| LiveWorld RPG | GPL-3.0-or-later |
| Everything in `poems/` | Copyright © 1989-2026 Sean Mullen, all rights reserved. **Not** under the GPL |
| Eggdrop scripts with a GPL-3.0-or-later header | GPL-3.0-or-later |
| `uno.tcl` (Mark A. Day, James Lu), `alltools.tcl` (Eggheads Development Team) | GPL-2.0-or-later |
| `Duck_Hunt.tcl` and `duck_hunt/` (Menz Agitat) | CC BY-NC-SA 3.0, non-commercial use only |
| `StairsAndSlides.tcl` (TCLScripts.NET) | GPL-3.0 |
| `bseen.tcl` (Bass), `spychan.tcl` (MeTroiD), `BlackScrabble.tcl` (TCLScripts.NET), `linkcheck.tcl` and `textcheck.tcl` (forked from r1ck of DALnet) | No confirmed licence; see the notices |
| `Scrabble.db`, the word list (SCOWL, Kevin Atkinson and others) | Free to share with its notice, `WORDLIST-LICENCE.txt`, which is beside it in `eggdrop/data.zip` |

The games are unofficial. Names such as Monopoly, Clue, Risk, The Game of Life, Battleship, Scrabble and Uno belong to their owners.
