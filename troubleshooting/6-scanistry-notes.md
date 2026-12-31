# Scanistry Notes

Short answers for everyday use, for version 0.5-33. The complete guides come with the program and lie in its own folder (user guide, commands, troubleshooting, helper programs, penetration test). Commands that start with `sudo` ask for your password.

## 1. Quick look

| Question | Where, or command |
|---|---|
| Which version? | `dpkg-query -W scanistry` |
| Does everything run? | `sudo scanistry-av-admin status` and `sudo scanistry-admin status` |
| Does it work? | `sudo scanistry-av-admin selftest` and `sudo scanistry-admin selftest` |
| Is the computer set up safely? | `sudo scanistry-av-admin checkup` |
| Warnings since the start | `sudo journalctl -b -p warning -o with-unit --no-pager \| grep -i scanistry` |

After an upgrade choose **Quit** in the menu of the panel icon and start the window again. Otherwise the old version stays open.

## 2. Updates

Open System > Updates, tick **Include Debian's backports** if you use them, press **Look now**, then **Install all updates**. The same in the terminal:

```
sudo scanistry-admin updates check
sudo scanistry-admin updates all
dpkg-query -W | grep '~bpo'          # what comes from backports
```

The overview has two cards that count different things:

| Card | Counts |
|---|---|
| System updates | New versions of what you have, from the source you already use |
| Backports | Programs you **could** move to backports to close a known hole |

So "up to date" and "1 fix available" can both be right. The second stays until you install it or Debian fixes the normal version: `sudo scanistry-admin fixes install PROGRAM`. There is no button to go back.

Who updates what by itself:

| What | By |
|---|---|
| Debian's security updates | `unattended-upgrades` |
| Programs from backports | `unattended-upgrades`, if its settings allow backports |
| Suricata, OpenSSH client from backports | Scanistry's own daily check |
| Scanistry | Nobody. You install the new `.deb` |

On Ubuntu and Linux Mint, `debsecan` can't judge the holes. Use Ubuntu Pro there. LMDE uses `debsecan`, like Debian.

## 3. Messages that look worse than they are

| Message | Meaning |
|---|---|
| "Your ClamAV installation is OUTDATED" | A newer version exists, but Debian doesn't have it yet. Wait. Don't install one from testing by hand |
| "Clamd was NOT notified" | Harmless. Scanistry's own scanner looks for new signatures by itself |
| `clamav-daemon` is off | Right. `scanistry-av-clamd.service` does its work |
| `suricata.service` is "enabled" but not running | Right. Scanistry runs Suricata its own way |
| Kernel tainted, number 65536 | Harmless, comes from blocking inside the kernel |
| Hundreds of holes from `debsecan` | One hole counts once for each package. `linux-libc-dev` alone brings hundreds and can't be attacked |
| "Operation not permitted" when you start a new program | It is being checked. Start it again after a second |
| Files of ClamAV's early channel in `/etc/apt/` | Scanistry made them. Remove them with `sudo scanistry-av-admin engine-repo remove`, not with `rm` |

## 4. When it blocks something harmless

1. Open Detections and read the name and the reason.
2. If you built the file yourself, or it is unchanged from its maker, choose **Not a threat**. That counts for exactly this content. An edited file can be reported again.
3. Restore it from Quarantine.

Don't exclude whole folders and don't ignore a signature that also finds real malware. IRC programs are a common false alarm, because much Linux malware talks over IRC.

- Your own builds: `sudo scanistry-av-admin private-add FOLDER` keeps them from being looked up online. They are still scanned.
- Never run the scripts of the test lab's `guest` folder on a real computer. They open back doors on purpose.

## 5. Keys (all free, none needed)

| Key | Brings | From |
|---|---|---|
| abuse.ch | The hourly list of known malware, the biggest gain | auth.abuse.ch |
| VirusTotal | Looks up the fingerprint of new programs | virustotal.com, your name > API key |
| SecuriteInfo | More ClamAV signatures | securiteinfo.com, the long part in the download links |

```
sudo scanistry-av-admin abusech-set-key
sudo scanistry-av-admin vt-set-key
sudo scanistry-av-admin securiteinfo-set-key
sudo scanistry-av-admin clamav-extras-status
```

Paste the key, press Enter, then Ctrl+D. Nothing is shown, and it stays out of the command history. To remove one, use `...-clear-key`.

## 6. Mail when something happens

Use an **app password**, never your normal one. For Gmail: turn on 2-Step Verification, then Google Account > Security > App passwords.

```
sudo scanistry-av-admin config alert_email_to you@example.org
sudo scanistry-av-admin config alert_email_from you@example.org
sudo scanistry-av-admin config alert_smtp_host smtp.example.org
sudo scanistry-av-admin config alert_smtp_port 465
sudo scanistry-av-admin config alert_smtp_user you@example.org
sudo scanistry-av-admin email-set-password
sudo scanistry-av-admin config alert_email true
sudo scanistry-av-admin email-test
```

If nothing arrives, look in the spam folder and at `sudo scanistry-av-admin email-status`.

## 7. Helper programs

Scanistry runs without these. They are only for building and testing it.

| Programs | For | Remove them? |
|---|---|---|
| pyflakes3, vulture, flake8, shellcheck, pylint, mypy, bandit, codespell | Checking the code | Yes, any time |
| nodejs | Tests of the browser part | After the last build |
| nmap, openssh-client | Penetration test | If you don't use them yourself |
| qemu-system-x86, qemu-utils | Virtual machines for builds, tests and training | Last. Training needs them |
| cmake, debhelper, qt6-…-dev, libkf6…-dev, meson | Building KVIrc and HexChat | Yes, about 500 MB |

`sudo apt purge --autoremove NAME` shows first what will go. Answer **n** if a program you use is in the list.

**Keep:** `python3-numpy`, `genisoimage`, `bubblewrap`, `apparmor-utils`, `debsecan`, `lynis`, `rkhunter`, `aide`, and `build-essential`, `tcl-dev`, `libssl-dev`, `zlib1g-dev` if you compile Eggdrop.

## 8. Penetration test: when and how

One full test for the current version is worth it. After that, only when the firewall, blocking, Suricata or the downloads change, or when a part of Scanistry opens a port. Not by the calendar.

- Two throwaway virtual machines on a closed network. Never the real computer, the router or other devices.
- Part A: repeat the small test of the lab. Part B: attack from the second machine: port scans (all ports, TCP, UDP, IPv4, IPv6), floods and broken packets, password guessing, forged addresses, hostile download servers, and attacks while a service restarts.
- Test blocking on and off. Each hole gets a test of its own, so that it can't come back.
- It doesn't replace an expert from outside.

## 9. Limits

- No scanner finds everything. In the lab, version 0.5-16 caught 83 of 100 new samples with its own checks, 93 with the abuse.ch list, and gave no false alarm in 2,000 clean files.
- Updates, AppArmor and not running unknown programs still do most of the work.
- Whoever has root can switch any protection off. The tamper guard makes sure you hear about it: `sudo scanistry-av-admin guard-status`.
- It needs about 2 GB of memory, most of it for ClamAV's signatures.

## 10. Other programs that update themselves

**Opensky** looks for a new version on GitHub once a day (130 to 190 MB) and installs it when you quit. Turn it off under Settings > More > Updates.

## 11. Free sources of detection rules

For ClamAV: Sanesecurity, SecuriteInfo, URLhaus. For YARA: YARA Forge (start with its "core" set), signature-base, Elastic, ReversingLabs. Lists: abuse.ch, MalShare. Known good files: NIST NSRL, CIRCL hashlookup.

More rules mean more false alarms, so test against clean files after each new source. Test with samples from a **different** source than the rules, or the result looks better than it is. Read the license before you ship rules in a package.
