# Scanistry 0.5-36

For Debian 13. One program with one window: it protects the network, scans files, blocks bad websites and checks the
system. The packages are not signed; `SHA256SUMS` shows whether a file arrived whole.

| Here | What it is |
|---|---|
| `debs/` | The two packages to install |
| `docs/USER-GUIDE.md` | Install it and use it every day; questions and answers |
| `docs/Scanistry-Commands.docx` | Every command |
| `docs/Scanistry-Troubleshooting-Guide.docx` | When something goes wrong, and what every setting does |
| `source.zip` | The complete source, with its tests |

## Install

```bash
cd scanistry
```

```bash
sha256sum -c SHA256SUMS
```

```bash
sudo apt install ./debs/*.deb
```

Install both in one command, and keep only one version in `debs/`. `apt` adds what they need from Debian. Log out and in again
after the very first installation. Then check that it works; neither should end with a failure:

```bash
sudo scanistry-admin selftest
```

```bash
sudo scanistry-av-admin selftest
```

An upgrade keeps settings, keys and quarantine.

**Do you have 0.5-26 or older, with logins in PW Mgr?** Put them into another password manager first. This version has no password
manager any more, and only 0.5-26 or older opens the vault. Section 7 of the troubleshooting guide shows how.

| Package | Contents |
|---|---|
| `scanistry` | The window, the network and antivirus services, and the commands |
| `scanistry-lite` | Empty. It replaces the older package of that name |

## New in 0.5-36

- **You choose how often every scan and update runs** (System > Schedule, **How often**): every 6 or 12 hours, every day or once a week. Threat
  lists and signatures can come more often. ClamAV's own signatures, the YARA rules and the list of known malware are in the table too. In a
  terminal: `sudo scanistry-admin job-times set clamav-signatures 6h`. Until you change something, all runs as before.
- **ClamAV's pause is gone.** Before it loaded new signatures it checked nothing for up to a minute, and restoring a file waited for that. Only
  where "Keep scanning while new signatures load" is off, as it is by default.
- **Not a threat, Ignore:** a program marked or set so could still be refused at every start. It is not any more.
- **False messages:** "protection has stopped" while YARA was busy with one file, tamper alarms after switching real-time protection off, and
  "Another change is still running" that stayed for good.
- **Buttons:** each one of the window was tried. "Refresh" and "Save" on Reports and "Save" in Settings say that they did it.
- **Smaller corrections:** a missed e-mail, old finds announced again, a restore to a USB stick that was cut off, and a weekly full scan that
  counted as made without a scanner.

## New in 0.5-35

- **A training rests while the processor is hot.** From 85 °C it stands still until the processor is down to 75 °C, then it goes on by
  itself. The Training page says so meanwhile, and the log says at the end how hot it got. A computer that does not show the temperature
  of its processor, as most virtual machines, trains as before.
- **A training in a terminal** (`scanistry-av-train run`) stays on one processor core, like one that is started in the window.

## New in 0.5-34

- **The antivirus self-test works again.** In 0.5-33 it reported one failure on every computer: `a test file written to /tmp was NOT
  caught within 15 s`. Protection was not affected. The self-test's own file had a name that 0.5-33 takes for Scanistry's own and leaves
  alone. Other files in `/tmp` were caught as before.

## New in 0.5-33

- **Updates are left alone.** What an update of Debian, Ubuntu or Linux Mint is putting together is only reported when a signature matches
  it, never moved or locked: the start files of a new kernel, drivers built by DKMS, and Ubuntu's release upgrade. Only folders that
  belong to root count. A user's folder with such a name is treated like any other.
- **So are package files (`.deb`)** of Debian, Ubuntu and Linux Mint, known by the signed package lists of `apt`, and Scanistry's own folders
  and services. Packages from a PPA or another source are checked as before.
- **An unchanged copy of an installed program** can be started. 0.5-32 left it where it was, but refused to start it.
- **A threat list can no longer keep `apt` from an update server.**
- **10 rules of Suricata** that could never report anything work now.
- **Known holes (CVEs) on Ubuntu and Linux Mint:** Scanistry names Ubuntu Pro (`pro security-status`, `pro cves`), because `debsecan` only
  knows Debian. Linux Mint Debian Edition uses `debsecan`.
- Flatpak and Snap apps do not come from these packages, so a find in them is still treated like any other. All this was tried on
  imitations of these updates, not yet on a real Ubuntu or Linux Mint.

## New in 0.5-32

- **Exact copies of Debian's files stay where they are.** When a signature matches a file with exactly the content of a file of an
  installed Debian package, Scanistry only reports it, as it does for the file itself. A copy that was changed in any way still goes
  into quarantine, and so does a file you blocked yourself.
- **Why it matters:** on 30 December 2026 an extra ClamAV signature (`Sanesecurity.Shelter.Malware.Linux.BPFDoor`) matched Debian's
  `libsystemd-shared` by mistake. A kernel update had just copied that library to `/var/tmp`. The copy went into quarantine, and the
  start files of the new kernel were made without it.
- **Did that happen to you?** Look for `libsystemd-shared` in Antivirus > Quarantine or Detections. If it is there, install this
  version and make the start files again **before you restart**: `sudo update-initramfs -u -k all`
- **The explanation of a find** names the Debian package the file comes from.

## New in 0.5-31

- **AIDE is an extra now**, as `tshark` is: Scanistry no longer installs it along. Where it is installed it stays and works as before.
  To add it, press **Install AIDE** in System > Changed Files.
- **AIDE's check has a day and a time of its own**, Tuesdays at 08:00 unless you choose another. In System > Schedule, **Show the AIDE
  check** selects it. The weekly system audit is debsecan, Lynis and rkhunter.
- **When AIDE is removed**, the window says so at once instead of showing the last result.
- **Security Advice no longer recommends `apt-listbugs`**: it can stop security updates without a word. If you installed it on that
  advice, remove it: `sudo apt purge apt-listbugs`. Scanistry's own updates now go past it.

## New in 0.5-30

- **Every scan and update can have a day and a time of your own** in System > Schedule. With a day, a job runs only on that day;
  "Every day" protects best. Only Debian's own AIDE check has no day to choose.
- **A time for "Looking for system updates"** is no longer refused when Updates > Update checks says every 12 hours or once a week. It
  takes the place of that choice.
- **A threat list that cannot be downloaded** keeps its last copy for 8 days instead of 7.

## New in 0.5-29

- **A start time you chose stays.** In System > Schedule it could go back to the old one while the last change was still being saved.
- **System > Updates:** the same correction for Update checks.
- **Lists that cannot be used** look like it in the whole window.

## New in 0.5-28

- **The first 30 seconds after the computer starts:** the network service did not know the computer's own addresses yet, so a program
  that looked up a listed malware name in that time was not reported. Now it is.
- **System > Schedule and Updates** said in the first minute after the computer started that every timer is off. Only the display was
  wrong; the jobs ran.
- **`publicsuffix`** is not installed along any more. Only PW Mgr used it.

## New in 0.5-27

- **ScanistryShield and PW Mgr are no longer part of Scanistry.** The upgrade takes the extension out of the browsers; restart them
  afterwards. For ads and trackers, use an extension from your browser's own store. A password vault stays in your home folder.
- **You choose when scans and updates start:** System > Schedule, or `sudo scanistry-admin job-times`. **Spread them out** lets them
  run one after the other instead of all around midnight.
- **A training started in the window** uses one processor core, so the computer stays cooler.
- **The threat list of URLhaus** is asked for up to four times when its download breaks off.
- **Changed Files** no longer reports a package that was installed while the baseline was being made.
- **The window keeps its size** when every monitor is switched off.

## New in 0.5-26

- **The kernel sensor no longer misses single events.** Its reader could make the kernel believe that there was no room for them.
  The loading of a kernel module, or a program that becomes root, could be missed this way too.
- **The threat list of URLhaus is fetched compressed**, 8.5 MB instead of about 60. Its downloads were often cut off before.

## New in 0.5-25

- **Full scans read the whole disk.** In the versions before, a full scan checked no files at all and still looked clean. Quick
  scans, scans of chosen folders and real-time protection were not affected. **After the upgrade, run one full scan.**
- **A false alarm no longer locks** Suricata's rules or the records of AIDE.
- **A full scan's list is short:** finds with the same proven cause share one entry. The log names each one.
- **A shutdown in the middle of an update** no longer leaves packages half installed.
- **Cleared firewall rules are noticed**, for IPv6 too, and the spare firewall takes over until `ufw` is back.
- **A newer model for Linux programs:** 98.4 % of newer malware found, with 0.10 % false alarms.

## New in 0.5-18 to 0.5-24

- **Scripts have a detection model of their own:** 92.9 % of new malware scripts found, with 0.09 % false alarms. Code hidden in a
  script as base64 or hex is decoded and scored too.
- **The model for Windows programs reports more:** 95.1 % of newer malware instead of 88.3 %, for more false alarms, about 5 in
  1,000 clean programs. Its findings are only reports; nothing goes to the quarantine for them.
- **13 corrections after a code review** by OpenAI Codex. None was a way in from outside.
- **Installing over SSH no longer locks you out:** the firewall stays off until you choose, and the installation shows the commands.
- **If Suricata ends by itself** while the inline IPS is on, it is started again.
- **An installation no longer hangs** at "Restarting services".
- **Logs > Scanistry** opens at once, and the threat list of URLhaus is taken again.

## New in 0.5-16 and 0.5-17

- **A hole closed:** when another program emptied the firewall, the inline IPS stayed without its rules until its next start.
  Traffic went past it unchecked, and nothing said so. Its rules are back within about a minute now.
- **The panel icon looks every 5 seconds** instead of every 30. It turns orange, with the reason, when the state of a part cannot
  be understood, or when a scheduled scan, checkup or audit failed.
- **The YARA check no longer pauses** when very many files are open.
- **Every table explains a row** on a double-click.

Every change: `zless /usr/share/doc/scanistry/changelog.Debian.gz`.

## Build it yourself

In the folder with `source.zip`; the programs a build needs come from Debian:

```bash
unzip source.zip
```

```bash
cd scanistry-0.5-36 && sudo apt build-dep . && dpkg-buildpackage -b -us -uc
```

The packages are then beside that folder.

## Good to know

- No scanner catches everything. In the project's own test of 24 December 2026 (version 0.5-16), Scanistry's own checks caught 83 of
  100 malware samples, and 93 with the list of abuse.ch, where the samples came from too. Version 0.5-36 has not been measured.
- It can take a harmless file, program or website for a threat. Look at a finding before you delete anything.
- It is made for Debian 13 with KDE and tested there only. The code of 0.5-18 was reviewed by a program, OpenAI Codex, not by a
  human expert, and without a live attack test. Please report a security hole in private, on the **Security and quality** tab of this
  repository.

## Licence

GPL-3.0-or-later; the text is `LICENSE` in `source.zip`. It comes without any warranty.

Used, but not included: Debian's packages (ClamAV, Suricata, PyQt6 and others), the threat data that is downloaded while it runs
(abuse.ch, Spamhaus, the Suricata rules of Emerging Threats, Sanesecurity and others), and EMBER2024, with which the model for
Windows programs was trained. They keep their own terms. Sanesecurity's public key is included, only to check the signature of its
lists.
