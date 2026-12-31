# BSD: FreeBSD, GhostBSD and OpenBSD

Install, harden, run a desktop and repair. Names such as `USER`, `em0` and `ada0p2` are examples: put in your own. Commands with `sudo` work the same with `doas`. The commands come from the older manuals and were corrected against the projects' own notes; they were not run again on a BSD machine for this edition.

## 1. Which version (checked 30 December 2026)

| System | Newest | Good to know |
|---|---|---|
| FreeBSD 15 | 15.2, 15 December 2026 | 15.1 gets fixes until 31 March 2027. 15.0 ended on 30 September 2026 |
| FreeBSD 14 | 14.5, September 2026 | 14.4 ends on 31 December 2026 |
| GhostBSD | 26.2, 28 October 2026 | Built on FreeBSD 15.1. New installer with disk encryption. MATE desktop on XLibre |
| OpenBSD | 8.0, 20 October 2026 | A release gets fixes for about a year |

GhostBSD follows FreeBSD by a few months. That is no danger as long as its fixes keep coming. Move from 26.1 to 26.2: 26.1 sits on FreeBSD 15.0, which gets no more fixes. Run `sudo pkg upgrade update-station`, restart, then use Update Station.

**Old advice to forget:** GhostBSD left OpenRC in 2021. Commands such as `rc-update` and `rc-service` no longer apply. FreeBSD and GhostBSD both use `sysrc` and `service`.

## 2. The short list

1. Check the image before you write it: `sha256 FILE.iso` must match the maker's list.
2. Choose ZFS and disk encryption (GELI) in the installer. Encryption is hard to add later.
3. Update at once, then every week.
4. Turn on one firewall that refuses everything coming in.
5. Work as a normal user in the `wheel` group, with `doas` or `sudo`.
6. Turn off services you don't use.
7. Make a boot environment before every larger change.
8. Copy your files to another disk. Snapshots on the same disk are no backup.

## 3. Updates

```
sudo pkg update
sudo pkg upgrade
sudo pkg audit -F            # packages with known holes
freebsd-version -kru         # kernel, running kernel, base system
```

How the base system gets its fixes depends on how it was installed:

| System | Command |
|---|---|
| `pkg info FreeBSD-runtime` finds something | The base comes as packages, `pkg upgrade` updates it too |
| It finds nothing (classic FreeBSD) | `sudo freebsd-update fetch install` |
| GhostBSD | Update Station or `pkg upgrade`, never `freebsd-update` |

Restart when the kernel changed. If `freebsd-version -k` and `-r` differ, you still run the old one.

- Check installed files: `sudo pkg check -s -a` (changed) and `sudo pkg check -d -a` (missing parts).
- News of holes: security.freebsd.org.
- `portsnap` and `portaudit` are out of date. Fetch the ports tree with `git`, look for holes with `pkg audit`.

### A way back: boot environments

```
sudo bectl create before-update
bectl list
sudo bectl activate before-update     # then restart
```

You can also choose one in the boot menu. This is safer than `zfs rollback` on a running system, which throws away everything newer than the snapshot.

### Snapshots of your files

```
sudo zfs snapshot -r zroot@$(date +%Y%m%d)
zfs list -t snapshot
sudo zfs send -R zroot@DATE | ssh backup@SERVER 'zfs receive -u pool/pc'
```

`zfstools` can make them on a schedule (`pkg install zfstools`).

## 4. Disk encryption

```
geli status                                    # ACTIVE is right
sudo geli backup /dev/ada0p2 /safe/ada0p2.eli  # keep it on another disk
sudo geli setkey -n 1 /dev/ada0p2              # second passphrase
```

- Without that backup, a damaged header means the data is gone, even with the right passphrase.
- Swap: put `.eli` behind the device name in `/etc/fstab` (`/dev/ada0p3.eli none swap sw 0 0`). It gets a new key at every start.
- While the computer sleeps, the disk stays unlocked. Shut it down when you travel.

ZFS can also forbid programs in temporary folders. Some builds need `/tmp`, so go back to `exec=on` if one fails:

```
sudo zfs set exec=off setuid=off zroot/tmp
sudo zfs set setuid=off zroot/var/tmp
```

## 5. Users

```
sudo pw groupmod wheel -m USER
sudo pkg install doas
```

`/usr/local/etc/doas.conf` needs one line:

```
permit persist :wheel
```

Try `doas id` in a second window. Only when it shows `uid=0`, lock root: `sudo pw lock root`.

- Never use `nopass` (doas) or `NOPASSWD` (sudo), not even for `pkg`: whoever can install packages without a password owns the system.
- Password rules are in `/etc/login.conf`. Run `sudo cap_mkdb /etc/login.conf` after every change. Long passwords help. Changing them every 90 days doesn't.
- Use `umask 027` and `chmod 750 ~`, so other users can't read your files.

## 6. Firewall with pf

FreeBSD has two firewalls, pf and ipfw. Use one. `service -e | grep -E 'pf|ipfw|firewall'` shows what starts. The file `bsd-rc.conf` in the `configs` folder uses ipfw with the ready-made type `workstation`, which is enough for a desktop.

For pf, find your network card with `ifconfig` and write `/etc/pf.conf`:

```
ext_if = "em0"
table <bruteforce> persist

set skip on lo0
set block-policy drop
scrub in all

# Only with fail2ban:
#anchor "f2b/*"

block log all
block in quick from <bruteforce>
antispoof quick for $ext_if

pass out quick all keep state
pass in inet proto icmp icmp-type { echoreq, unreach, timex }
pass in inet6 proto icmp6 icmp6-type { echoreq, unreach, toobig, timex, paramprob, neighbrsol, neighbradv, routeradv }

# Only when you use SSH:
#pass in on $ext_if proto tcp to port 22 keep state \
#   (max-src-conn 5, max-src-conn-rate 3/30, overload <bruteforce> flush global)
```

```
sudo pfctl -nf /etc/pf.conf                  # only checks
sudo sysrc pf_enable=YES pflog_enable=YES
sudo service pf start
sudo service pflog start
```

**The last matching rule wins**, unless a rule says `quick`. The old sample files ended with `block log all`. That line would have blocked everything, your own connections too. One of them also let in every TCP and UDP connection. Use the file above instead.

Don't block 192.168.x.x on a computer at home: that is your own network.

| Do this | Command |
|---|---|
| Load the rules again | `sudo pfctl -f /etc/pf.conf` |
| Show rules, connections, counters | `sudo pfctl -sr`, `-ss`, `-si` |
| Watch what is blocked | `sudo tcpdump -n -e -ttt -i pflog0` |
| Show the list of blocked addresses | `sudo pfctl -t bruteforce -T show` |
| Free one address | `sudo pfctl -t bruteforce -T delete ADDRESS` |
| Free all after a day | `sudo pfctl -t bruteforce -T expire 86400` |
| Off and on | `sudo pfctl -d`, `sudo pfctl -e` |

**Locked out over SSH?** Before you load new rules, order a way back: `echo 'pfctl -d' | sudo at now + 5 minutes`. When you can still get in, remove it with `sudo atrm NUMBER`.

**"no IP address found":** the card's name is wrong. **Sharing a connection:** `sudo sysrc gateway_enable=YES`. From FreeBSD 15 on, pf also understands OpenBSD's `nat-to` and `rdr-to`; before that only `nat on` and `rdr on`.

### fail2ban

```
pkg search fail2ban                          # the name contains the Python version
sudo pkg install pyXXX-fail2ban
sudo sysrc fail2ban_enable=YES
```

Take the `#` off the `anchor "f2b/*"` line and load pf again. Then write `/usr/local/etc/fail2ban/jail.local`:

```
[DEFAULT]
banaction = pf
bantime = 1h
findtime = 10m
maxretry = 5
ignoreip = 127.0.0.1/8 ::1

[sshd]
enabled = true
logpath = /var/log/auth.log
```

```
sudo service fail2ban start
sudo fail2ban-client status sshd
sudo fail2ban-client set sshd unbanip ADDRESS
sudo pfctl -a "f2b/sshd" -t f2b-sshd -T show
```

fail2ban makes its own tables below the anchor. The older way, with a table of your own and a rewritten `pf.conf` action, is no longer needed.

## 7. SSH

Leave it off on a desktop. If you need it, the settings are the same as in the Linux handbook. Two things are different here:

- Also set `KbdInteractiveAuthentication no`. Without it, FreeBSD still accepts passwords through PAM.
- Turn it on with `sudo sysrc sshd_enable=YES`, check with `sudo sshd -t`, then `sudo service sshd restart`.

Try the key in a second window before you turn passwords off.

## 8. Services and settings

```
service -e                    # what starts
sockstat -46l                 # what listens
sudo sysrc NAME_enable=NO
sudo service NAME onestop
```

Usually not needed on a desktop: `sshd`, `sendmail`, `inetd`, `rpcbind`, `nfs_server`, Bluetooth (`hcsecd`, `sdpd`, `bthcid`), `avahi_daemon` (finding printers), `cupsd` (printing).

```
sudo sysrc clear_tmp_enable=YES
sudo sysrc syslogd_flags="-ss"         # the log service doesn't listen on the network
sudo sysrc sendmail_enable=NONE
```

Safe settings for `/etc/sysctl.conf` (the complete file is `bsd-sysctl.conf` in the `configs` folder):

```
security.bsd.see_other_uids=0
security.bsd.see_other_gids=0
security.bsd.see_jail_proc=0
security.bsd.unprivileged_read_msgbuf=0
security.bsd.unprivileged_proc_debug=0
security.bsd.hardlink_check_uid=1
security.bsd.hardlink_check_gid=1
kern.randompid=1
net.inet.tcp.blackhole=2
net.inet.udp.blackhole=1
net.inet.icmp.drop_redirect=1
net.inet.ip.redirect=0
```

Load them with `sudo service sysctl restart`. ASLR has been on by default for 64-bit programs since FreeBSD 13. `sysctl kern.elf64.aslr.enable` must show 1.

### securelevel and locked files

| Level | What it stops |
|---|---|
| -1, 0 | Nothing (normal) |
| 1 | Loading kernel modules, removing locks from files |
| 2 | Also writing to disks directly |
| 3 | Also changing firewall rules |

```
sudo sysrc kern_securelevel_enable=YES kern_securelevel=1
sudo chflags schg /boot/loader.conf          # lock
sudo chflags noschg /boot/loader.conf        # unlock, not possible from level 1 on
```

It can only be lowered by a restart. This is for servers. On a desktop it gets in the way of graphics drivers and updates. Don't lock `/etc/master.passwd`: nobody could change a password. Don't make logs append-only unless you also change `newsyslog`, or they can't be rotated.

## 9. Keep risky programs apart

X11 lets every program in your session read keys and see other windows. So:

- Make a second user only for banking and e-mail, and log out of the first one.
- Run IRC bots and servers in a jail, never as root.

A jail with Bastille:

```
sudo pkg install bastille
sudo sysrc bastille_enable=YES
sudo bastille setup
sudo bastille bootstrap 15.1-RELEASE update
sudo bastille create irc 15.1-RELEASE 10.17.89.10
sudo bastille pkg irc install eggdrop
sudo bastille console irc
```

One jail for each service. The jail's release must not be newer than the system's. Jails need updates too: `sudo bastille update 15.1-RELEASE` and `sudo bastille pkg irc upgrade`.

**HexChat** has had no maintainer since February 2024. Use KVIrc, WeeChat, irssi or Halloy.

## 10. Notice changes

| Tool | Start | Good for |
|---|---|---|
| `pkg check -s -a` | At once | Changed files of packages |
| AIDE | `pkg install aide` | Any changed file |
| Lynis | `sudo lynis audit system` | A list of things to improve |
| chkrootkit | `sudo chkrootkit -q` | Known rootkits. Often wrong on BSD (`bindshell`, `lkm`, `sniffer`) |
| logcheck | `pkg install logcheck` | Mails log lines you haven't marked as normal |
| auditd | `sudo sysrc auditd_enable=YES` | Who logged in, who became root |

### AIDE

In `/usr/local/etc/aide.conf` leave out what always changes:

```
!/var/log
!/var/run
!/var/tmp
!/tmp
!/dev
!/var/db/pkg
!/var/db/aide
```

```
sudo aide --init
sudo mv /var/db/aide/aide.db.new /var/db/aide/aide.db
sudo aide --check
```

Make the first list on a clean system and keep a copy on another disk. After each update check first, then `sudo aide --update` and move the new list into place. Never do that after a suspected break-in: the old list is your evidence.

For a daily check put a small script in `/usr/local/etc/periodic/daily/`. Its output comes in root's daily mail.

### Audit log

Set `flags:lo,aa` in `/etc/security/audit_control`, then:

```
sudo service auditd start
sudo praudit /var/audit/current
sudo auditreduce -c lo /var/audit/current | praudit     # logins
```

Logs: `/var/log/auth.log` (logins), `/var/log/messages`, `/var/log/security`. `newsyslog` rotates them.

## 11. FreeBSD with KDE Plasma

**Before you start:** in the BIOS turn Secure Boot off and leave UEFI on. Write the memstick image with `dd` or balenaEtcher. In the installer choose Auto (ZFS) and put your user in `wheel` and `video`.

```
freebsd-update fetch install             # or pkg upgrade, see section 3
pkg update && pkg upgrade
pkg install sudo nano
bectl create before-desktop
```

### Graphics first, and try it before you make it permanent

```
pkg install drm-kmod
fwget                                    # firmware for your card
pw groupmod video -m USER
kldload amdgpu                           # Intel: i915kms
```

The screen should switch to its full size. Only then:

```
sysrc kld_list+="amdgpu"
```

NVIDIA: `pkg install nvidia-drm-kmod`, `sysrc kld_list+="nvidia-drm"` and `hw.nvidiadrm.modeset="1"` in `/boot/loader.conf`.

### Desktop

```
pkg install xorg kde sddm seatd noto-basic firefox
sysrc dbus_enable=YES seatd_enable=YES sddm_enable=YES
echo 'net.local.stream.recvspace=65536' >> /etc/sysctl.conf
echo 'net.local.stream.sendspace=65536' >> /etc/sysctl.conf
reboot
```

`glxinfo -B` must name your card. `llvmpipe` means the graphics driver isn't working.

| Problem | Try |
|---|---|
| Black screen | Ctrl+Alt+F2, then `sysrc sddm_enable=NO`, restart, and check the driver |
| It doesn't start at all | Boot menu: single user. `zfs set readonly=off zroot/ROOT/default`, `zfs mount -a`, `sysrc kld_list=""`. Or choose the boot environment `before-desktop` |
| The driver doesn't match the kernel | After every new release: `pkg upgrade -f drm-kmod`, or build it from ports |
| No driver for your card yet | `pkg install xf86-video-scfb`, slow but works |
| No network | `ifconfig`, then `sysrc ifconfig_em0="DHCP"`, `service netif restart` |
| No sound | `cat /dev/sndstat`, then `sysctl hw.snd.default_unit=NUMBER` |
| It doesn't wake up from sleep | `sysctl hw.acpi.lid_switch_state=NONE` |

**Before a new release** (15.1 to 15.2): make a boot environment, turn `kld_list` and SDDM off, upgrade, install the driver again, turn both back on.

In a virtual machine: `virtualbox-ose-additions` (VirtualBox) or `open-vm-tools` with `xf86-video-vmware` (VMware). You don't need `drm-kmod` there.

## 12. OpenBSD desktop

```
doas pkg_add xfce xfce-extras            # or mate, or kde-plasma
doas usermod -G operator USER
doas rcctl enable messagebus
doas rcctl start messagebus
```

In `~/.xsession` one line: `exec startxfce4` (MATE: `exec mate-session`, KDE: `exec startplasma-x11`). Then log in through `xenodm` or type `startx`.

Fixes: `doas syspatch` for the system, `doas pkg_add -u` for packages, `doas sysupgrade` for the next release.

## 13. When you think someone got in

1. Pull the network cable. Don't restart yet.
2. Look: `w`, `last`, `sockstat -46`, `ps auxww`, `crontab -l`, `/etc/crontab`, `service -e`.
3. Copy `/var/log` and `/var/audit` to another disk.
4. Compare with AIDE and `pkg check -s -a`, best from a live stick.
5. Install again from a checked image, bring back only your own files, change all passwords from a clean computer.
