# Scanistry: user guide

For 0.5-36, 31 December 2026: how to install it and use it every day, and answers to questions.

- Every command: `Scanistry-Commands.docx`, and the manual pages, such as `man scanistry-admin`.
- When something goes wrong, and what every setting does: `Scanistry-Troubleshooting-Guide.docx`.

## 1. Install or upgrade

```bash
cd scanistry
```

```bash
sha256sum -c SHA256SUMS
```

```bash
sudo apt install ./debs/*.deb
```

Install both files in one command. Then:

1. **Log out and in again**, only after the very first install.
2. **Look whether it works:**

```bash
sudo scanistry-admin selftest
```

```bash
sudo scanistry-av-admin selftest
```

**Coming from 0.5-26 or older:** ScanistryShield and PW Mgr are no longer part of Scanistry. The installation takes ScanistryShield
out of the browsers; restart them afterwards. A password vault stays in your home folder, and only 0.5-26 can read it.

**Remove:** `sudo apt remove scanistry` keeps the settings and the quarantine; `purge` deletes them.

## 2. The window

Open **Scanistry** from the menu or click its icon in the panel.

| Page | What is there |
|---|---|
| Overview | The state of every part, and what needs you, worst first |
| Network | Incidents and alerts (**Explain**, **Fix**, **Resolve**), blocks, firewall, web sites, live traffic |
| Security, Exploits | Advice for this computer with the commands; known holes in installed programs |
| Antivirus | Scans, detections, quarantine, protection settings, training, e-mail alerts |
| Updates | Debian's updates, and how often to look for them |
| System | Services, open ports, changed files, rootkit check, and when each scan and update starts (**Schedule**) |
| Reports, Logs | Reports now or on a schedule; what happened, in plain words |
| Settings, Help | Settings of every part; the guide inside the program |

- Red is critical, amber needs a look, green is healthy, blue is information.
- **The icon in the panel** is blue while everything is fine, orange when something needs a look, and red when something is
  critical or a virus was found. Hold the mouse over it to read why. It looks every 5 seconds. A virus in quarantine turns
  the icon orange after **Explain** and blue after **Mark solved** (Antivirus > Detections).
- The window locks after 5 minutes without use. Looking never needs a password; changes do. After the password for a
  change that weakens protection, such changes do not ask again for 5 minutes. Stopping protection always asks.
- **Double-click a row** for an explanation: what it is, whether it needs you, and what you can do. It changes nothing.
- **F5** reads the page again.
- **Clear** in Logs only hides older lines. The system's own log is never deleted.

## 3. When scans and updates start (System > Schedule)

At their standard times several jobs start around midnight. **Spread them out** gives each a time of its own, one after the
other, so the computer stays cooler. For a time of your own, select a job, choose how often, the day and the time, and press
**Use this time**. **Back to the standard times** undoes it. Only times change; no job starts because of it.

**How often** can be chosen for every scan and update: every 6 or 12 hours, every day or once a week. The threat lists and the extra
ClamAV signatures can also come every 4 or 8 hours. ClamAV's own signatures, the YARA rules and the list of known malware have no time
of day, only how often: the YARA rules from every 6 hours to once a week, the other two from every hour to once a day. New signatures
every hour protect best. A scan more than once a day keeps the computer busier and warmer.

**Show the AIDE check** selects Scanistry's own AIDE check, which needs AIDE (**Install AIDE** in System > Changed Files).
**Day** can be chosen for every job except Debian's daily AIDE check. With a day, a job runs only on that day; **Every day** protects
best. "On its days" (the scheduled scan) means the days chosen in Antivirus > Protection Settings. For a job that runs several times a
day you choose the first start after midnight, and the others follow from it.

## 4. Train the models (Antivirus > Training)

Scanistry has three models: for Linux programs, for scripts and for Windows programs. This page makes newer ones. "Linux programs and
scripts" trains the first two from the same samples.

1. Tick Linux, Windows or both, and press **Update training**. It goes on in the background until you log out, on one processor core. From
   85 °C it rests until the processor is down to 75 °C.
2. When a new model does better, **Use the new models** appears.
3. **Back to the models that came with Scanistry** undoes it.

| | Linux programs and scripts | Windows |
|---|---|---|
| Learns from | New malware from abuse.ch, and this computer's programs as the clean side | EMBER2024: measurements of 2.9 million programs |
| Is also tried on | A newest fifth that it has not learnt from | New Windows malware from abuse.ch, if the needs of the Linux side are there (up to 3 GB a time) |
| Needs | Your free abuse.ch key, `qemu-system-x86`, `qemu-utils`, `genisoimage`, `bubblewrap` | `python3-numpy`, `gcc`, about 32 GB of disk |
| Takes | About an hour | 10 to 15 minutes, and 23 GB of download the first time |

Malware is never run. It is measured in a throwaway virtual machine that reaches only Debian and abuse.ch.

The line under the table says how much of the new Windows malware the model in use finds. If that stays near the number in the table, the
model keeps up. Training every day is fine: each day of abuse.ch is read only once.

**Automatic training** (only on a computer where a timer starts trainings; the packages bring none): **Switch off** and **Switch on**, and the
percentage at which it switches itself off, 95 % at first. It counts what both models find, Linux programs and scripts. After that a
training starts only with **Update training**.

**Before you reinstall the system:** press **Back up training…** and save the file on a USB stick. Afterwards press
**Restore training…**, then save your abuse.ch key again: it is never in the file. Your settings and documents need
a backup of their own.

## 5. If you think you are under attack

Print this part: during an attack you may not be able to open it.

1. **Cut the network.** In Scanistry: **Network**, then **Cut off network** at the top, then **Yes**. It may ask for your
   password. The network stays off, also after a restart, until you press **Connect network**. If the window does not open,
   pull the cable or switch Wi-Fi off.
2. **Unplug USB sticks and backup disks.** Scanistry's good copies do not cover USB sticks.
3. **Open Antivirus > Detections.** If a program is frozen, press **End program**, then **Restore files** to get documents
   back. Do not press **Let it continue** unless you know the program.
4. **Take a photo of the screen** with your phone: the names, the times and any message.
5. **Do not pay a ransom,** and do not trust websites that sell a "recovery key".
6. **Change your passwords from another, clean device:** e-mail first, then the bank, then the rest.
7. **If you are not sure the computer is clean, reinstall Debian** and put back only your documents, not programs.

The same as the button, in a terminal (`status` shows it, `off` connects again):

```bash
sudo scanistry-admin network-cutoff on
```

**Who can help:** https://www.nomoreransom.org has free tools that unlock files after some kinds of ransomware. In the United
States, report the crime at https://www.ic3.gov. Call your bank at once if you typed bank or card details.

**Prepare now:** a copy of your documents on a USB disk that you unplug afterwards, and a Debian install stick. Open a
few files from the backup to see that it works.

## 6. Questions and answers

**A program I just made or downloaded says "Operation not permitted".** It is refused once while it is checked. Start it
again a second later. Programs on a USB stick are checked again each time it is plugged in.

**Which settings mark the kernel as tainted?** Three under Antivirus > Protection Settings: "Do that check in the kernel"
when you switch it off, "Keep an unknown program waiting" and "Only programs I allow" when you switch them on. The mark is
harmless and stays until you restart. `cat /proc/sys/kernel/tainted`: 0 is not tainted, 65536 is this mark alone.

**How much memory does it use?** About 2.1 GB here with everything on. More than half are ClamAV's signatures; Suricata
takes about 0.6 GB while it blocks network attacks (inline).

**Do updates install themselves?** Only security updates, and only if you switch that on under Updates.

**Is port 22 open?** No. Scanistry never opens an SSH port. If you need it: `sudo scanistry-admin ufw-ssh allow 22`.
Since 0.5-19: if you install Scanistry while you work on that computer over SSH, the firewall stays off
until you choose, so that you are not locked out. The installation shows the commands.

**I use Quad9 in the router. Is that enough?** Yes, for everything that asks the router. Firefox can go past it: in its
settings under Privacy & Security, DNS over HTTPS, choose Off, or Max Protection with
`https://dns.quad9.net/dns-query`.

**Can I put the browser in a box?** Firefox has its own sandbox. For risky sites, add a second Firefox from Flatpak and
keep Debian's for every day.

**Do I need uBlock Origin, Lynis, USBGuard or Wazuh?** uBlock Origin is a good choice: since 0.5-27 Scanistry has no blocker
for ads and trackers inside the browser. Lynis is used by the weekly audit. USBGuard is worth it only if strangers can reach the computer.

**Which keys are worth having?** abuse.ch (free): it adds the hourly list of known malware, the biggest single gain.
VirusTotal and SecuriteInfo are optional. Everything works without keys.

**Why does ClamAV's update say "Waiting for Debian"?** The corrected 1.4.7 needs a newer library than Debian 13 has.
Scanistry keeps the risky readers off and installs a corrected version by itself. Do not install 1.4.7 by hand.

**Is it as good as a paid suite?** Not proven. Version 0.5-16 caught 83 of 100 new samples with its own checks and 93 with abuse.ch's
list, with no false alarm in 2,000 clean files. Paid suites are tested on far more samples.

**Is it safe against quantum computers and AI?** Scanistry keeps no secrets that a quantum computer could
open. There is no AI in it that could be tricked, and an AI agent with your mouse cannot switch protection off without your password.

**Does Scanistry encrypt my disk?** No. Without disk encryption, someone who takes the computer can read it.
