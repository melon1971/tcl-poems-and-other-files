# Reporting a security problem in Scanistry

Please report security holes in private, not in a public issue:

1. Open the **Security and quality** tab of this repository.
2. Press **Report a vulnerability**.

Only the maintainer sees the report. If the button isn't there, open a normal issue that says only that you found a security
problem in Scanistry, without any details, and wait for an answer. Ordinary bugs are welcome as normal issues.

## What helps

- The version: `dpkg-query -W scanistry`
- The system and its version, such as Debian 13, Ubuntu 24.04 or Linux Mint 22
- What an attacker needs first: nothing, a web page, a program of the same user, or root
- What they gain, and the steps or a small file that shows it
- Whether you want to be named when it is fixed

Leave out real passwords, keys and personal files.

## What to expect

Scanistry is made by one person in their free time. There is no reward money and no promised answering time. Only the newest
version gets fixes. Please give a fix reasonable time before you publish the details.

## What counts

- A program, a web page or another user gets rights, passwords or files that they should not have.
- A check, a block or the quarantine can be got around or switched off without the administrator password.
- A service that runs as root can be made to change or show the wrong file.
- An ordinary user or program gets a malicious file taken for a part of an update, for an unchanged package file of Debian, Ubuntu or
  Linux Mint, or for Scanistry's own, so that it is only reported and stays (since 0.5-33).

These are known limits, not holes:

- Malware that already runs as root. What root puts into the folders of an update is only reported, on purpose.
- Malware that no signature or rule knows yet.

Test only on computers that are yours, best in a virtual machine.
