# Buying a Linux Computer

Mini PCs, laptops, desktops and small servers up to $2,500 with up to 64 GB of memory, for Debian. Models, prices and support were looked up on **10 December 2026** and not again for this edition. "est." is an estimate. Memory was scarce in 2026, so prices can be higher when you buy.

## 1. Before you buy

- [ ] Search the exact model at **fwupd.org/lvfs/devices** and look for a recent "System Firmware". Then Debian updates the BIOS by itself.
- [ ] Look it up at **ubuntu.com/certified** or **catalog.redhat.com/hardware**. If it is certified, Debian works too.
- [ ] Read the maker's support page: BIOS updates in the last 6 to 12 months, and support for how long?
- [ ] The BIOS has a password, Secure Boot with your own keys, and IOMMU (protection against devices that read memory).
- [ ] Is the memory soldered? How much fits in?
- [ ] Server: the management controller is included, and BIOS updates cost nothing.
- [ ] Compare with business resellers and refurbished business computers. Those often cost half.

## 2. How the makers are graded

| Grade | BIOS updates |
|---|---|
| A | Through `fwupdmgr` or Discover, like other updates. Best choice |
| A-srv | Server: through its management controller, whatever system runs |
| B | Linux maker with its own update program |
| C | From a USB stick or the BIOS itself, no Windows needed. Usually 1 to 3 years |
| D | Rare, missing, or only with Windows. Avoid |

| Maker or line | Updates through fwupd? |
|---|---|
| Lenovo ThinkCentre, ThinkStation, ThinkPad; Dell Pro and XPS; HP Elite and Pro; Framework; Star Labs | Yes. Check the exact model, above all with HP |
| System76, Tuxedo, Protectli | Own program |
| ASUS NUC | Not confirmed |
| Minisforum, Beelink, ASRock DeskMini | No, from a USB stick |
| GMKtec, Geekom, AceMagic | No, and updates are rare |

## 3. Which processors are current

| Current | Still fine | Leave it |
|---|---|---|
| AMD Ryzen AI 400, AI Max 300 | AMD Ryzen AI 300, Ryzen 9000 | AMD Ryzen 7000, 8000 and 200 (Zen 4) |
| Intel Core Ultra 300 | Intel Core Ultra 200 | Intel Core 12 to 14, Core Ultra 100, N100 to N305 |
| AMD EPYC 4005, 8005, 9005, 9006 | Intel Xeon 6300 | Xeon E-2300 and E-2400, EPYC 4004 and older |
| Radeon RX 9000, Intel Arc B390, NVIDIA RTX 50 | Radeon 890M and 8060S | NVIDIA GTX 900 and 10, Radeon RX 6400 |

- "Leave it" is about **new** computers at full price. One you own works on, and an N100 is fine as a router.
- Watch for new names on old chips: the Ryzen 200 series is Zen 4.
- AMD's Zen 6 for desktops and Intel's Nova Lake were expected early in 2027.
- AMD and Intel graphics work out of the box. NVIDIA needs its own driver.

## 4. How much memory

| Memory | Enough for |
|---|---|
| 16 GB | Desktop, office, a few containers |
| 32 GB | Desktop and 2 to 4 virtual machines. Best value |
| 64 GB | Many virtual machines, AI models at home, a ZFS storage server |

Two modules are faster than one. Soldered memory can't be extended: choose the right size at once.

## 5. Best picks

| For | Model | Grade | Price |
|---|---|---|---|
| Small and well supported | Lenovo ThinkCentre M75q Gen 6, Ryzen AI 7 PRO 450GE | A | from €999 |
| Fastest mini PC | Framework Desktop 64 GB, Ryzen AI Max+ 395 | A | about $1,640 |
| Most cores in a mini PC | Minisforum MS-A2, Ryzen 9 9955HX | C | $1,500 to 1,700 |
| Laptop | Lenovo ThinkPad T14 Gen 7, Core Ultra 7, 32 GB | A | from $1,618 |
| Desktop | Build your own with AM5 and Ryzen 9 9950X | C | $1,400 to 2,000 est. |
| Desktop, ready made | System76 Thelio Prime | B | from $1,599 |
| Server | Supermicro or own build with EPYC 4005 | A-srv | $1,500 to 2,500 est. |

## 6. More to choose from

### Mini PCs

| Model | Processor | Memory | Grade | Price |
|---|---|---|---|---|
| Lenovo ThinkCentre M90q Gen 6 | Core Ultra 9 285T | up to 64 GB | A | $1,100 to 1,800 est. |
| Dell Pro Micro Plus | Core Ultra 7 265 | up to 64 GB | A | $1,300 to 1,800 est. |
| HP EliteDesk 8 Mini G2i | Core Ultra 300 | up to 64 GB | A or C | $900 to 1,500 est. |
| ASUS NUC 16 Pro | Core Ultra 300 | up to 64 GB | C | from $559 |
| ASUS ExpertCenter PN55 | Ryzen AI 9 HX 470 | up to 64 GB | C | $800 to 1,400 est. |
| System76 Meerkat | Core Ultra 7 255H | up to 64 GB | B | $900 to 1,300 est. |
| Beelink SER9 Pro | Ryzen AI 9 HX 370 | 32 GB, soldered | C | about $1,149 |
| ASRock DeskMini X600 | Ryzen 9 9900 | up to 64 GB | C | $900 to 1,300 est. |

### Laptops

| Model | Processor | Memory | Grade | Price |
|---|---|---|---|---|
| Lenovo ThinkPad T14s Gen 7 | Core Ultra 7 or Ryzen AI PRO 400 | 32 GB | A | $1,500 to 2,300 est. |
| Dell Pro 14 or 16 with Ubuntu | Ryzen AI 7 PRO | 32 to 64 GB | A | about $1,330 |
| Dell XPS 14 with Ubuntu | Core Ultra 300 | up to 64 GB | A | $1,500 to 2,500 est. |
| Framework Laptop 13 Pro | your choice | up to 64 GB | A | from $1,199 |
| System76 Lemur Pro | Intel | up to 64 GB | B | $1,399 to 1,923 |
| Tuxedo InfinityBook Pro 14 | Ryzen AI 9 HX 370 | up to 64 GB | B | €1,300 to 2,000 est. |

Leave out models with a Snapdragon (ARM) processor.

### Desktops

| Model | Processor | Grade | Price |
|---|---|---|---|
| Dell Pro Max Tower T2 | Core Ultra 9 285K | A | $1,800 to 2,500 est. |
| HP Z2 Tower G1i | Core Ultra 9 285K | A or C | $1,800 to 2,500 est. |
| Lenovo ThinkStation P3 Ultra Gen 2 | Core Ultra 9 285 | A | $1,500 to 2,500 est. |
| Lenovo ThinkCentre M75s Gen 6 | Ryzen AI 7 PRO 450G | A | from €1,059 |

### Small servers (all A-srv, up to 64 GB with error correction)

| Model | Processor | Price |
|---|---|---|
| Lenovo ThinkSystem ST45 V3 | EPYC 4005, not 4004 | $1,200 to 2,500 est. |
| Lenovo ThinkSystem ST50 V3 | Xeon 6315P or 6369P | from $1,469 |
| Dell PowerEdge T160 | Xeon 6300 | from $1,399 |
| HPE ProLiant MicroServer Gen11 | Xeon 6300 | $1,500 to 2,500 est. |

For the same money, EPYC 4005 has up to 16 newer cores, Xeon 6300 has 8 older ones.
