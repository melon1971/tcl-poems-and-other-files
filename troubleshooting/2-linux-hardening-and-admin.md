# Linux Hardening and Admin

For Debian 13 (trixie), with a chapter for openSUSE Leap 16. Current versions in December 2026: Debian 13.8, openSUSE Leap 16.1. Words in CAPITALS and in `<angle brackets>` are placeholders.

Work in this order: updates, firewall, accounts, SSH, then the rest. Change one thing at a time. When you change SSH or the firewall on a distant server, keep the old session open until a new one works.

## 1. The short list

| Do this | Desktop | Server |
|---|---|---|
| Automatic security updates | Yes | Yes |
| Firewall that refuses incoming connections | Yes | Yes |
| Processor updates and firmware | Yes | Yes |
| Turn off services you don't use | Yes | Yes |
| Kernel settings from `99-hardening.conf` | Yes | Yes |
| AppArmor on (Debian) or SELinux on (openSUSE) | Yes | Yes |
| Encrypted disk | Laptop: yes | If someone could take it |
| Backups you have tried to restore | Yes | Yes |
| SSH with keys only | Remove SSH if you don't use it | Yes |
| fail2ban | No | Yes, if SSH is reachable |
| File watching (AIDE) and audit log | Optional | Yes |
| USBGuard | Optional | Optional |

## 2. Updates and firmware

### Package sources

Debian 13 uses `/etc/apt/sources.list.d/debian.sources`:

```
Types: deb
URIs: http://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: http://security.debian.org/debian-security
Suites: trixie-security
Components: main non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
```

The old one-line format in `/etc/apt/sources.list` still works. Don't use both for the same source.

### Firmware and processor updates

```
sudo apt update
sudo apt install firmware-linux amd64-microcode
```

Use `intel-microcode` for an Intel processor. Restart, then look with `grep . /sys/devices/system/cpu/vulnerabilities/*`.

### Automatic security updates

```
sudo apt install unattended-upgrades apt-listchanges needrestart
sudo dpkg-reconfigure -plow unattended-upgrades
```

### See what is still open

```
apt list --upgradable
sudo needrestart
cat /var/run/reboot-required
debsecan --suite trixie --only-fixed
```

- `debsecan` works only on Debian. On Ubuntu and Mint use `pro security-status`.
- Look up one hole at security-tracker.debian.org.
- **Don't take single packages from testing.** They bring core libraries with them that no longer get security updates for your Debian. Wait, or look in trixie-backports.
- After an update of ClamAV, restart it, because the old version stays in memory: `sudo systemctl restart clamav-daemon`

## 3. Install Debian safely

- Get the netinst image from debian.org and check it: `sha256sum -c SHA256SUMS --ignore-missing`, and `gpg --verify SHA256SUMS.sign SHA256SUMS`.
- Choose "Guided - use entire disk and set up encrypted LVM". You can't add it easily later.
- On a server, select only "SSH server" and "standard system utilities".
- Leave Secure Boot on.
- Separate partitions for `/home`, `/var` and `/tmp` help on servers. On a desktop, one partition is fine.

## 4. Firewall

### ufw, the simple way

```
sudo apt install ufw
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw enable
sudo ufw status verbose
```

On a server, allow SSH **before** you turn it on: `sudo ufw limit 22/tcp`. Then add only what you offer, such as `sudo ufw allow 443/tcp`.

### nftables, by hand

Use this or ufw, never both. `/etc/nftables.conf`:

```
flush ruleset
table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    iif lo accept
    ct state established,related accept
    ct state invalid drop
    meta l4proto { icmp, ipv6-icmp } accept
    tcp dport 22 ct state new limit rate 10/minute accept
  }
  chain forward { type filter hook forward priority 0; policy drop; }
  chain output { type filter hook output priority 0; policy accept; }
}
```

```
sudo nft -c -f /etc/nftables.conf
sudo systemctl enable --now nftables
```

The table type `inet` covers IPv4 and IPv6 together. Never block all of ICMPv6, because IPv6 needs it.

## 5. Accounts and sudo

```
sudo passwd -S root
sudo passwd -l root
sudo adduser NAME
sudo usermod -aG sudo NAME
```

- Lock root only when your own `sudo` works.
- Change sudo settings only with `sudo visudo`. Never use `NOPASSWD: ALL`.
- `sudo apt install libpam-pwquality`, then `minlen = 14` in `/etc/security/pwquality.conf`. Length counts more than special characters.
- Changing passwords every 90 days is outdated. Change one when it may have leaked.
- Accounts with empty passwords, or a second root: `sudo awk -F: '($2==""){print $1}' /etc/shadow` and `awk -F: '($3==0){print $1}' /etc/passwd`. Only `root` may appear.

## 6. SSH

Don't need it? `sudo systemctl disable --now ssh`. Otherwise make a key on your own computer and copy it over:

```
ssh-keygen -t ed25519
ssh-copy-id NAME@server.example.com
```

Test the login with the key first. Then create `/etc/ssh/sshd_config.d/10-hardening.conf` on the server:

```
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
AllowTcpForwarding no
AllowUsers NAME
```

```
sudo sshd -t && sudo systemctl reload ssh
```

- The service is called `ssh` on Debian and `sshd` on openSUSE.
- Lists of ciphers from old guides aren't needed. Current OpenSSH chooses safe ones, and old lists turn off the newer, quantum-safe ones.
- `Protocol 2` and `ChallengeResponseAuthentication` are old names. Leave them out.
- Another port only makes the log quieter. It isn't protection.

### fail2ban

On Debian, `sudo apt install fail2ban` protects SSH right away. Put your own values in `/etc/fail2ban/jail.local`. Never edit `jail.conf`, because updates replace it.

```
[DEFAULT]
bantime = 1h
findtime = 10m
maxretry = 5
bantime.increment = true
ignoreip = 127.0.0.1/8 ::1

[sshd]
enabled = true
backend = systemd
```

```
sudo fail2ban-client -t
sudo systemctl restart fail2ban
sudo fail2ban-client status sshd
sudo fail2ban-client set sshd unbanip 192.0.2.10
```

If it doesn't ban, test the rule with `sudo fail2ban-regex systemd-journal sshd`. If you use another SSH port, add `port = 2222`.

## 7. Kernel settings

Install the file from the `configs` folder. It explains every setting, and it has been used on a Debian 13 desktop with KDE:

```
sudo install -m 644 -o root -g root 99-hardening.conf /etc/sysctl.d/99-hardening.conf
sudo sysctl --system
grep . /proc/sys/net/ipv6/conf/*/accept_redirects
```

| Setting | Side effect |
|---|---|
| `kernel.io_uring_disabled = 2` | Some databases get slower. Use 1 if something fails. |
| `kernel.kexec_load_disabled = 1` | No crash dumps with kdump. Off again only after a restart. |
| `kernel.yama.ptrace_scope = 1` | A debugger needs `sudo` to attach to a running program |
| `net.ipv4.conf.all.rp_filter = 2` | None. The strict value 1 can break VPNs. |
| `net.ipv6.conf.*.use_tempaddr = 2` | Outgoing connections use changing addresses |

- Don't switch off user namespaces on a desktop. Browsers and Flatpak use them for their own protection.
- For IPv6, every device has its own value, so the file uses `*`. `all` alone doesn't reach devices that exist already.
- A deleted line keeps working until you restart.

### Boot options

Debian already turns on `vsyscall=none`, `init_on_alloc=1` and `randomize_kstack_offset=on`. These four can be added:

```
echo 'GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT init_on_free=1 slab_nomerge page_alloc.shuffle=1 debugfs=off"' | sudo tee /etc/default/grub.d/99-hardening.cfg
sudo update-grub
```

After the restart, `cat /proc/cmdline` shows them. If the computer doesn't start, press `e` in the GRUB menu, delete the words, press Ctrl+X, and then remove the file and run `sudo update-grub`.

### Kernel modules you don't need

`/etc/modprobe.d/hardening.conf`:

```
install dccp /bin/false
install sctp /bin/false
install rds /bin/false
install tipc /bin/false
```

Some guides also block `squashfs`, `udf` or `usb-storage`. That breaks Snap, some DVDs, or every USB stick.

## 8. Services

```
sudo ss -tulpn
systemctl list-unit-files --type=service --state=enabled
sudo systemctl disable --now NAME
```

- Often not needed: `cups-browsed`, `ModemManager`, `avahi-daemon` (it finds printers and TVs), `bluetooth`.
- Databases and caches belong on `127.0.0.1`: `bind-address = 127.0.0.1` for MariaDB, `bind 127.0.0.1 ::1` for Redis, `listen_addresses = 'localhost'` for PostgreSQL.

### Lock a service in

`sudo systemctl edit NAME`, then:

```
[Service]
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictSUIDSGID=yes
LockPersonality=yes
ReadWritePaths=/var/lib/NAME
```

`systemd-analyze security NAME` rates it. Add the lines step by step and test after each one. `MemoryDenyWriteExecute=yes` breaks programs that make code while they run, such as Java and JavaScript.

## 9. AppArmor

```
sudo apt install apparmor-utils apparmor-profiles
sudo aa-status
sudo journalctl -k | grep -i apparmor | grep DENIED
```

- Try a new profile in complain mode first (`sudo aa-complain FILE`), use the program for a few days, look at what it logged with `sudo aa-logprof`, then use `sudo aa-enforce FILE`.
- Don't enforce every profile in the folder at once.
- If a program fails, repair its profile. Don't turn AppArmor off.
- `configs/apparmor-kvirc` is a ready profile for the IRC program KVIrc.

## 10. Notice changes

### AIDE

It remembers every system file and shows what changed.

```
sudo apt install aide
sudo aideinit
sudo aide --config /etc/aide/aide.conf --check
```

After your own updates, make a new list: `sudo aide --config /etc/aide/aide.conf --update`, then `sudo cp /var/lib/aide/aide.db.new /var/lib/aide/aide.db`. Keep a copy on a stick, because an intruder can change the one on the computer.

### Audit log

`sudo apt install auditd`, then `/etc/audit/rules.d/99-local.rules`:

```
-w /etc/passwd -p wa -k identity
-w /etc/shadow -p wa -k identity
-w /etc/sudoers -p wa -k sudo
-w /etc/sudoers.d/ -p wa -k sudo
-w /etc/ssh/ -p wa -k ssh
-w /etc/cron.d/ -p wa -k cron
```

```
sudo augenrules --load
sudo ausearch -k identity -ts today
```

### Other checks

- `sudo lynis audit system` gives a list of suggestions. It is a list of ideas, not a school mark.
- `rkhunter` and `chkrootkit` often raise false alarms. After an update you trust: `sudo rkhunter --propupd`.
- Programs that run with root's rights: `sudo find / -xdev -perm /6000 -type f`
- Files anyone can change: `sudo find / -xdev -type f -perm -0002`
- Send a server's logs to a second machine, because intruders delete them.

## 11. Desktop with KDE

- Lock the screen after 3 to 5 minutes and after sleep. Turn off automatic login.
- Clipboard: 1 to 5 entries, and don't keep them after you log out.
- Browser: automatic updates, uBlock Origin, HTTPS-Only Mode, Enhanced Tracking Protection "Strict".
- For programs from Flathub, take away the access to your files with Flatseal.

### USBGuard

It blocks unknown USB devices. **If your keyboard isn't in the list, you lock yourself out**, so plug in everything you trust first:

```
sudo apt install usbguard
sudo usbguard generate-policy | sudo tee /etc/usbguard/rules.conf
sudo chmod 600 /etc/usbguard/rules.conf
sudo systemctl enable --now usbguard
sudo usbguard list-devices
sudo usbguard allow-device -p NUMBER
```

## 12. Web server and database

- Get the certificate with `certbot` and test the renewal: `sudo certbot renew --dry-run`.
- Allow only TLS 1.2 and 1.3. The Mozilla SSL Configuration Generator writes the right lines for your version.
- Hide versions: `server_tokens off;` (nginx), `ServerTokens Prod` (Apache). Turn off directory lists.
- Headers that help: `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Content-Security-Policy`, and `Strict-Transport-Security` once HTTPS works for sure. `X-XSS-Protection` is outdated.
- PHP: `expose_php = Off`, `display_errors = Off`, `allow_url_include = Off`, and secure, HttpOnly cookies.
- Database: `sudo mariadb-secure-installation`, no root login from outside, one user per program with only the rights it needs.

## 13. Backups

Three copies, two kinds of storage, one not connected. This script keeps 14 days. `-mindepth 1` matters: without it, the old version of this script could delete the whole backup folder.

```
#!/bin/bash
set -euo pipefail
umask 077
base=/var/backups/daily
dir="$base/$(date +%Y%m%d)"
mkdir -p "$dir"
tar czf "$dir/etc.tar.gz" /etc
tar czf "$dir/home.tar.gz" /home
find "$base" -mindepth 1 -maxdepth 1 -type d -mtime +14 -exec rm -rf {} +
```

Copy the folder to another machine or an encrypted disk, for example with `rsync -a` or `borg`. Restore one file every month to see that it works.

## 14. When you think someone got in

1. Disconnect the network. Don't switch the computer off yet.
2. Write down what you see: `last -a | head -30`, `sudo lastb | head -30`, `sudo ss -tunap`, `ps auxf`.
3. New files of the last day: `sudo find / -xdev -mtime -1 -type f`
4. Look at `crontab -l`, `/etc/cron.d`, `systemctl list-timers` and `~/.ssh/authorized_keys`.
5. Copy the logs to another machine.
6. Change your passwords from a clean computer.
7. If it is confirmed, install the system again and bring back only your own files. A cleaned system can't be trusted.

## 15. Repair the boot loader

### You see `grub>` or `grub rescue>`

Find the partition that holds `/boot/grub`, then start by hand. `(hd0,gpt2)` is an example:

```
ls
ls (hd0,gpt2)/boot/grub
set root=(hd0,gpt2)
set prefix=(hd0,gpt2)/boot/grub
insmod normal
normal
```

If only `grub>` comes, load the kernel yourself. The Tab key completes the names:

```
linux /boot/vmlinuz-<version> root=/dev/<root-partition> ro
initrd /boot/initrd.img-<version>
boot
```

Once Debian runs, use `sudo update-grub` and `sudo grub-install`.

### Nothing starts: use a live stick

Look at `lsblk -f`. The big `ext4` partition is the system, and the small `vfat` one is EFI. With an encrypted disk, first run `sudo cryptsetup open /dev/<partition> disk`, then `sudo vgchange -ay`. In these commands the system is `sda2` and EFI is `sda1`. On NVMe disks they are called `nvme0n1p2` and so on.

```
sudo mount /dev/sda2 /mnt
sudo mount /dev/sda1 /mnt/boot/efi
for d in dev proc sys run; do sudo mount --rbind /$d /mnt/$d; done
sudo chroot /mnt /bin/bash
apt install --reinstall grub-efi-amd64-signed shim-signed
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=debian
update-grub
exit
sudo reboot
```

On an old computer without `/sys/firmware/efi`, leave out the EFI partition and use only `grub-install /dev/sda` and `update-grub`.

| Problem | What to do |
|---|---|
| Windows starts by itself after its update | `sudo efibootmgr` shows the numbers. `sudo efibootmgr -o 0002,0000` puts Debian first. |
| "no such partition", "file not found" | Wrong partition in `set root` |
| Disk errors | Start from the live stick, don't mount, `sudo fsck -f /dev/sda2` |
| A new disk has another UUID | Compare `sudo blkid` with `/etc/fstab`, then `sudo update-grub` |
| `/boot` is full | `sudo apt autoremove --purge`. Keep at least two kernels. |

## 16. Your own packages and the terminal

- Install a downloaded package with the path in front: `sudo apt install ./NAME.deb`. "Unsupported file" means the path is wrong.
- The note "performed unsandboxed as root" is normal for files in your home folder.
- Install a new version over the old one. `purge` also deletes the settings.
- Repair: `sudo apt install --reinstall ./NAME.deb`, or `sudo apt --fix-broken install`. Go back: `--allow-downgrades`.
- Check a download first: `sha256sum -c SHA256SUMS`

**A password got into the terminal history.** Change the password first. Then find the line with `history | grep WORD` (not with the password itself), delete it with `history -d NUMBER`, and save with `history -w`. `history -c && history -w` deletes everything. On Debian, a command that starts with a space isn't saved.

## 17. openSUSE Leap 16

Leap 16 uses SELinux, firewalld and Btrfs snapshots from the start. YaST is gone; its place is taken by Cockpit and Myrlyn. Leap 16.1 also offers a mode with a read-only system.

| Task | Command |
|---|---|
| Install updates | `sudo zypper refresh`, `sudo zypper patch` |
| Only security | `sudo zypper patch --category security` |
| Is this hole fixed? | `zypper list-patches --cve=CVE-YYYY-NNNN` |
| What must restart | `sudo zypper ps -s`, `zypper needs-rebooting` |
| SELinux on? | `getenforce` must say Enforcing |
| What was blocked | `sudo ausearch -m avc -ts recent` |
| Allow another SSH port | `sudo semanage port -a -t ssh_port_t -p tcp 2222` |
| Repair file labels | `sudo restorecon -Rv /srv` |
| Firewall | `sudo firewall-cmd --list-all` |
| Close Cockpit | `sudo firewall-cmd --permanent --remove-service=cockpit`, then `--reload` |
| Snapshot before a change | `sudo snapper create -d "before change"` |
| Go back | Start the snapshot from the GRUB menu, then `sudo snapper rollback` |
| New GRUB menu | `sudo grub2-mkconfig -o /boot/grub2/grub.cfg` |

- Don't turn SELinux off when something is blocked. Find the message and repair the label or the setting.
- Snapshots are on the same disk, so they are no backup.

For daily security updates, create `/etc/systemd/system/security-patch.service`:

```
[Unit]
Description=Install security patches

[Service]
Type=oneshot
ExecStart=/usr/bin/zypper --non-interactive patch --category security
```

And `/etc/systemd/system/security-patch.timer`:

```
[Unit]
Description=Daily security patches

[Timer]
OnCalendar=daily
RandomizedDelaySec=1h
Persistent=true

[Install]
WantedBy=timers.target
```

Then `sudo systemctl daemon-reload` and `sudo systemctl enable --now security-patch.timer`.
