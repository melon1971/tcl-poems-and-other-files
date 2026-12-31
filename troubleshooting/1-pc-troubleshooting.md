# PC Troubleshooting

For Debian 13 with KDE Plasma. Most of it also works on Ubuntu, Linux Mint and other systems with systemd. Words in CAPITALS and in `<angle brackets>` are placeholders.

## 1. Look here first

| What you see | Go to |
|---|---|
| The screen freezes, or everything is slow | Section 2 |
| It freezes while copying to a USB stick | Section 3 |
| The network comes up late or drops at the start | Section 4 |
| The printer isn't found, or nothing prints | Section 5 |
| ACPI or BIOS errors in the log, firmware warnings | Section 6 |
| The memory seems to be full | Section 7 |
| Many `<defunct>` speech processes | Section 8 |
| A video doesn't play, or Firefox logs a decode error | Section 9 |
| A message in the log that looks bad | Section 10 |
| Protect password files and private folders | Section 11 |
| The computer doesn't start | The Linux handbook, "Repair the boot loader" |

These commands help with nearly every problem:

```
sudo journalctl -b -p warning --no-pager | tail -60
systemctl --failed
df -h
free -h
```

## 2. Freezes

### While it is frozen, before you touch the power button

1. Note the time. Does the mouse still move? Does sound still play?
2. Wait five minutes. A full write cache lets go by itself.
3. Press Ctrl+Alt+F3. If a text screen appears, only the desktop hangs. Log in there and restart it. This closes your open programs:

```
sudo systemctl restart sddm
```

4. If nothing answers, hold Alt+SysRq and slowly type R E I S U B, about a second for each key. This saves the disks and restarts. It needs the setting below.
5. Only hold the power button when all of that fails.

### Get ready for the next time

```
echo 'kernel.sysrq = 1' | sudo tee /etc/sysctl.d/99-zz-sysrq.conf
sudo sysctl --system
```

This lets anyone at the keyboard use the emergency keys. Debian's normal value, 438, already allows most of them.

### Afterwards, collect the evidence

```
journalctl --list-boots
sudo journalctl -b -1 -n 3 --no-pager
sudo journalctl -b -1 -p warning --no-pager | tail -60
sudo journalctl -k -b -1 --no-pager | grep -iE "amdgpu.*(timeout|reset|hang)|hung task|oom|I/O error"
```

"Journal stopped" at the end of the last start means a clean shutdown. Anything else means it was cut off.

### Find the cause

- **One program takes all the memory:** `ps -eo pid,comm,%mem,rss --sort=-rss | head -8`. A browser that has been open for days is the usual one. Close it completely and open it again.
- **Only the desktop is slow:** `systemctl --user restart plasma-plasmashell.service`. Your programs keep running.
- **Heat:** `sudo apt install lm-sensors && sensors`. Above about 90 °C without work, the cooling has a problem.
- **Graphics:** log in with "Plasma (X11)" for a few days, or set `media.hardware-video-decoding.enabled` to `false` in Firefox's `about:config`. Change it back if it makes no difference.
- **Bots and long jobs** shouldn't depend on the desktop. Run them in `tmux` or as a service, and use `sudo loginctl enable-linger YOURNAME`.

## 3. Freezes during a copy to a USB stick

Linux keeps copied data in memory and then writes it to the slow stick all at once. That can freeze the desktop for minutes. Make the pieces smaller:

```
printf 'vm.dirty_background_bytes = 16777216\nvm.dirty_bytes = 50331648\n' | sudo tee /etc/sysctl.d/99-usb-writeback.conf
sudo sysctl --system
```

- Use a port on the computer itself, not a hub, and always eject the stick before you unplug it.
- Watch `sudo dmesg -w` during the next copy. "reset high-speed USB device" or "I/O error" points to the stick or the port.
- After a crash, check the stick. Find it with `lsblk -f`, then, with its own name in place of `sdX1`:

```
sudo umount /dev/sdX1
sudo fsck -y /dev/sdX1
```

- Then copy the files again. Databases such as SQLite files must not be in use during a copy.

## 4. The wired network comes up late or drops

`sudo dmesg | grep -i "link is"` shows whether the connection goes up and down. If it tries 1000 Mbps again and again and ends at 100, the cable, the port or a Wi-Fi extender can't hold the higher speed.

1. Try another short Cat5e or Cat6 cable, and another port.
2. Look up the extender's port. Many only do 100 Mbps.
3. If it stays, fix the speed, so that the start doesn't wait. `nmcli connection show` gives the name:

```
sudo nmcli connection modify "Wired connection 1" 802-3-ethernet.auto-negotiate yes 802-3-ethernet.speed 100 802-3-ethernet.duplex full
sudo nmcli connection up "Wired connection 1"
```

To undo it:

```
sudo nmcli connection modify "Wired connection 1" 802-3-ethernet.speed 0 802-3-ethernet.duplex ""
```

`systemd-analyze critical-chain` shows what else delays the start.

## 5. Network printer

The examples are for a Brother laser printer. Other network printers work the same way. `PRINTER` is the name you give it.

### Set it up

Find its address in its own menu (Network > TCP/IP) or in the router's list of devices. In the router, reserve that address for the printer, so that it never changes. Then:

```
sudo lpadmin -p PRINTER -E -v ipp://<printer-address>/ipp/print -m everywhere
sudo lpadmin -d PRINTER
lp -d PRINTER /usr/share/cups/data/default-testpage.pdf
```

- One side only: `sudo lpadmin -p PRINTER -o sides-default=one-sided`
- `ipps://` is encrypted, but it often complains about the printer's own certificate.

### Nothing prints

```
systemctl status cups
lpstat -t
sudo tail -n 60 /var/log/cups/error_log
```

| What you find | What to do |
|---|---|
| CUPS isn't running | `sudo systemctl unmask cups.service cups.socket`, then `sudo systemctl enable --now cups.socket cups.service` |
| The queue uses a `.local` name | That needs Avahi. Turn Avahi on, or use the printer's address as above. |
| "toner-empty" | It takes jobs but prints nothing until you change the toner. |
| Old jobs block the queue | `cancel -a PRINTER` |
| No answer to `ping <printer-address>` | The printer is asleep, off or in another network. |

### Do without Avahi

Avahi finds devices in the home network. CUPS doesn't need it once the queue uses an address. Change the queue first, then:

```
sudo systemctl disable --now avahi-daemon.service avahi-daemon.socket cups-browsed.service
```

You lose the automatic search for printers and all `.local` names. To undo it, use `enable` in place of `disable`.

## 6. BIOS and firmware

### See what you have

```
sudo dmidecode -s system-product-name
sudo dmidecode -s bios-version
sudo dmidecode -s bios-release-date
fwupdmgr security
grep . /sys/devices/system/cpu/vulnerabilities/*
```

### Update it

1. Try Linux first. Lenovo, Dell, HP, Framework and others deliver updates this way:

```
fwupdmgr refresh
fwupdmgr get-updates
fwupdmgr update
```

2. If nothing is offered, look on the maker's support page for your exact model. Never take a BIOS from a forum or another model.
3. Write down your settings, plug in the power, copy the file to a FAT32 stick, and use the tool in the BIOS: EZ Flash (ASUS), M-Flash (MSI), Q-Flash (Gigabyte), Instant Flash (ASRock).
4. Don't touch it until it is done. Then check the settings: Secure Boot on, BIOS or SPI lock on, IOMMU on.

If the maker publishes no BIOS, write to their support. Ask for the newest one, its checksum, a way to install it without Windows, and which security fixes it contains.

### What the warnings of `fwupdmgr security` mean

| Warning | Meaning | What you can do |
|---|---|---|
| SPI write protection off | Malware with admin rights could change the BIOS | "BIOS Lock" in the setup. If it isn't there, only the maker can fix it. |
| UEFI memory protection off | The firmware doesn't protect its own memory | Only a BIOS update |
| Pre-boot DMA protection off | A USB4 or Thunderbolt device could read memory during the start | Look for it in the setup. Don't leave unknown devices plugged in. |
| Swap not encrypted | Passwords can end up on the disk | Section 11 |
| Kernel tainted | Often harmless | Section 10 |
| CET or encrypted memory not supported | The processor can't do it | Nothing |

### Processor flaws

Install `amd64-microcode` or `intel-microcode` from `non-free-firmware`. For many newer AMD laptop and mini-PC chips, the fix (for example for TSA) comes only with a BIOS update. For a home computer this is a low risk: somebody must already be running a program on it. A wrong BIOS is the greater danger.

Set a BIOS administrator password and keep it on paper. Without it, a stranger at the keyboard can switch Secure Boot off.

## 7. Where the memory goes

Look at "available" in `free -h`, not at "used". Linux fills free memory with recently read files and gives it back when a program needs it.

In Debian 13, `/tmp` is in memory. Every file left there takes memory until the restart. Linux removes files there after 10 days without use.

```
df -h /tmp
du -sh /tmp/* 2>/dev/null | sort -h | tail
sudo systemd-tmpfiles --clean
```

Never run `rm -rf /tmp/*`. Running programs keep files there.

## 8. Speech processes that pile up

`speech-dispatcher` reads text aloud. Browsers start it, and sometimes dead processes stay behind. They use no processor time or memory, and `kill` doesn't work on them. Their parent has to end.

```
ps -eo pid,ppid,stat,comm | awk '$3 ~ /^Z/'
pkill -TERM -x speech-dispatcher
```

To stop it from coming back:

- **Firefox:** set `media.webspeech.synth.enabled` to `false` in `about:config` and restart Firefox.
- **Chromium and Chrome:** start with `--disable-speech-api`. On Debian, put this in a file in `/etc/chromium.d/`:

```
export CHROMIUM_FLAGS="$CHROMIUM_FLAGS --disable-speech-api"
```

- **For good:** `systemctl --user mask speech-dispatcher.socket speech-dispatcher.service`. Not if anyone uses a screen reader such as Orca.

The script `sd-check.sh` in the `files` folder checks all of this. It changes nothing unless you add `--fix`.

## 9. Firefox

- **"Decode error" in the log:** a page tried to play a video that Firefox couldn't read. If nothing was wrong on the screen, ignore it.
- **A video you want doesn't play:** try another browser, and check a downloaded file with `ffprobe FILE`. Often `libavcodec-extra` is missing.

## 10. Messages that look worse than they are

| Message | Meaning |
|---|---|
| `ACPI BIOS Error` at the start | A mistake in the maker's firmware tables. Harmless. |
| `powerdevil ... /dev/i2c permission` | KDE tried to set the brightness of a monitor. Harmless. |
| NetworkManager repeats an IPv6 warning | IPv6 is off on that device. Harmless. |
| `drkonqi-coredump-processor failed` | KDE's crash reporter. `sudo systemctl reset-failed` clears it. |
| `Using fanotify permission checks ... tainting kernel` | A virus scanner holds files until they are checked. Harmless. It goes away with a restart. |
| Old Microsoft Secure Boot certificates have run out | Firmware doesn't look at the date. The certificates of 2023 matter now: `mokutil --db` lists them. |
| ClamAV: "Your ClamAV installation is OUTDATED" | Debian tests new versions first. The update comes with the normal ones. Don't take it from testing. |
| debsecan lists hundreds of holes | The same hole counts once for every package. What matters is whether a fix is waiting: `apt list --upgradable` |

`cat /proc/sys/kernel/tainted` shows the reason as a number: 0 is clean, 65536 is the scanner mark from the table.

## 11. Protect private files

- **Locking** (`chmod 600 FILE`, `chmod 700 FOLDER`) keeps out other accounts on this computer. It doesn't help against programs you start, or against somebody who takes the disk.
- **Encrypting** helps everywhere. The passphrase is what counts: five or more random words, written on paper.

| For | Use |
|---|---|
| Passwords and keys | KeePassXC. It can import a CSV file. Check every entry, then delete the CSV. |
| A folder | Plasma Vault, the padlock in the system tray |
| One file | `gpg --symmetric --cipher-algo AES256 FILE` or `age -p -o FILE.age FILE` |
| A USB stick or backup disk | KDE Partition Manager with "Encrypt with LUKS". This erases the disk. |
| Firefox's saved logins | Settings > Privacy & Security > Use a Primary Password |
| The whole computer | Choose "encrypted LVM" when you install Debian. Later it means installing again. |

- Don't use password-protected ZIP files or "encrypt online" websites.
- `shred` isn't reliable on an SSD. Only encryption from the beginning is.
- Never put password files, key files or a bot's folder on GitHub or in a shared folder.
- If a key or password was ever shown in a chat, a log or an upload, change it.

### Encrypt the swap space

Without this, passwords can stay readable on the disk. The new key is random at every start, so hibernation no longer works. **The wrong partition name destroys its data**, so look twice:

```
swapon --show
lsblk -o NAME,SIZE,TYPE,FSTYPE,PARTUUID
```

1. Back up `/etc/fstab` and `/etc/crypttab`.
2. `sudo swapoff -a`
3. In `/etc/crypttab`, add this line with the PARTUUID of the swap partition:

```
cryptswap PARTUUID=<partuuid-of-swap> /dev/urandom swap,cipher=aes-xts-plain64,size=512
```

4. In `/etc/fstab`, replace the old swap line with:

```
/dev/mapper/cryptswap none swap sw 0 0
```

5. In `/etc/initramfs-tools/conf.d/resume`, write `RESUME=none`. Then `sudo apt install cryptsetup`, `sudo update-initramfs -u -k all`, and restart.
6. `swapon --show` must now show `/dev/dm-0` or `cryptswap`.
