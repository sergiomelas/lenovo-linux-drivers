# Lenovo ACPI DSDT Archive & Contribution Guide

> **Maintainer:** Sergio Melas (`sergiomelas@gmail.com`) | **Master Database:** [`../PSREF/yogafan_v3_quirks_database.ods`](../PSREF/yogafan_v3_quirks_database.ods) | **Upstream Roadmap:** [`../../ROADMAP.md`](../../ROADMAP.md)

---

## Archive Structure (100 Audited Dumps)

| Folder | Count | Meaning |
|---|:---:|---|
| [`_Added/`](_Added/) | 20 | Verified DSDTs for models already supported in mainline / `hwmon-next` `yogafan.c` |
| [`_To add/`](_To%20add/) | 51 | Verified compatible EC tachometer registers — queued in [`ROADMAP.md`](../../ROADMAP.md) (Waves 1A–3) |
| [`_To explore/`](_To%20explore/) | 1 | Incomplete or mismatched dumps awaiting follow-up EC SSDT / DSDT |
| [`_Not Compatible/`](_Not%20Compatible/) | 28 | Verified incompatible with `yogafan` EC driver (`thinkpad_acpi`, WMI-only `lenovo-wmi-other`, fanless, or no ACPI tachometer) |

> [!NOTE]
> Modern Legion and LOQ laptops with Lenovo WMI fan interfaces are handled natively by the official `lenovo-wmi-other` driver.

---

## How to Extract Your DSDT on Linux

1. Install ACPI and DMI utilities:
   - **Debian / Ubuntu:**
     ```bash
     sudo apt install acpica-tools dmidecode
     ```
   - **Gentoo:** install `sys-power/iasl` (or `sys-power/pmtools`, which pulls `iasl`) and `sys-apps/dmidecode`.
2. Dump and decompile your DSDT (and EC SSDTs if needed):
   - **Debian / Ubuntu / Fedora (`acpica-tools`):**
     ```bash
     sudo acpidump -n DSDT -b    # or `sudo acpidump -b` to also dump all ssdt*.dat
     iasl -d dsdt.dat
     ```
   - **Gentoo (`sys-power/iasl`):**
     ```bash
     sudo acpidump -n DSDT -b    # or `sudo acpidump -b` to also dump all ssdt*.dat
     iasl -d dsdt.dat
     ```
   - **Gentoo (`sys-power/pmtools`):**
     ```bash
     sudo acpidump-pmtools -b -t DSDT -o dsdt.dat
     iasl -d dsdt.dat
     ```
3. Collect DMI hardware strings:
   ```bash
   sudo dmidecode -s system-family
   sudo dmidecode -s system-product-name
   ```

## How to Extract Your DSDT on Windows

1. Download the official portable Intel ACPICA tools (`acpidump.exe` + `iasl.exe`) from `acpica.org/downloads/binary-tools`.
2. Open **Terminal (Admin)** / **Command Prompt (Admin)** in the extracted folder and run:
   ```cmd
   acpidump.exe -n DSDT -b
   ```
   *(Or `acpidump.exe -b` to also dump all `ssdt*.dat` tables.)* This generates `dsdt.dat`.
3. Get your DMI metadata in PowerShell (`Version` = System Family, `Name` = Product Name):
   ```powershell
   Get-CimInstance Win32_ComputerSystemProduct | Select-Object Version, Name
   ```

> [!IMPORTANT]
> **Physical Fan-Count Verification (Anti-Phantom-Fan Rule):** Lenovo EC DSDT templates often declare `FANS`, `FA2S`, or `FASF` even on single-fan or fanless chassis. Before a model is queued for upstream submission, its real physical fan count is cross-checked against Lenovo's official **Hardware Maintenance Manual (HMM)** / Parts Lookup or a live user `Tested-by:` report.

## How to Submit Your Data

> [!TIP]
> Check the **[Upstream Roadmap (`../../ROADMAP.md`)](../../ROADMAP.md)** first — if your laptop is already verified in Waves 1A–3, you can help accelerate upstream submission by testing `yogafan.ko` locally and providing a `Tested-by:` report!

1. Open a new GitHub Issue titled: `[DSDT Entry] <Your Laptop Model Name>`
2. Attach a `.zip` with `dsdt.dat` **and `ssdt*.dat`** (run `sudo acpidump -b` in a temporary directory — on recent Intel/AMD platforms, `EC0`/`H_EC` fan fields often live inside an SSDT).
3. Include your `System Family`, `System Product Name`, and (if known) how many physical cooling fans your laptop has.

---

## Hall of Fame — Contributors & DSDT Providers

Heartfelt thanks to every community contributor who shared ACPI DSDT/SSDT dumps, hardware tests, or direct patches (also credited in [`Documentation/hwmon/yogafan.rst`](../../Commits/Yogafan/Next_in_Kernel/yogafan.rst)):

| Contributor | Hardware / Model(s) | Status |
|---|---|---|
| **Sarbajit Sarkar** | Lenovo LOQ 15IAX9 (`83GS`) | Added (Upstream) |
| **HinataKato** | XiaoXin Pro 13ARE 2020 | Added (Upstream) |
| **PenPenIsGod** | IdeaPad 3 15ALC6 (`82KU`), Legion Pro 7 16AFR10H (`83RU`) | Added (Upstream) |
| **wizard-28** | IdeaPad 3 15ALC6 Ub (`82KU`) | Added (Upstream) |
| **unlockxiaom** | Legion Pro 7 16AFR10H (`83RU`), Yoga Pro 7 14IAH10 (`83KF`), ThinkCentre M80q | Added (Upstream) • Not Compatible (`M80q`) |
| **Phani Pavan K** | Yoga Pro 7 14IAH10 (`83KF`) | Added (Upstream) |
| **Splarkszter** | Yoga 7 16ARP8 (`83BS`) | Added (Upstream) *(1-fan fix in Wave 1A)* |
| **GabboRocchia** | Legion Pro 7 16AFR10H (`83RU` 3rd fan) | Added (Upstream) |
| **dubhater** | IdeaPad 3 15ADA6 (`82KR`) | Added (Upstream) |
| **Voltair88** | IdeaPad 5 15ARE05 (`81YQ`) | Added (Upstream) |
| **magnumsolo** | Legion 7 16ACHg6 (`82N6`) | Added (Upstream) |
| **Dolik64** | Legion Slim 5 14APH8 (`82Y5`) | Added (Upstream) |
| **rzsn** | Legion Pro 7 16IAX10H (`83F5`) | Added (Upstream) |
| **slap2572** | Yoga 7 16IAH7 (`82UF`) | Added (Upstream) |
| **Lassebq** | YOGA 730-15IWL (`81JS`) | Added (Upstream) |
| **msourada** | Yoga Slim 7 15ILL9 (`83HM`) | Added (Upstream) |
| **geniusss87** | Yoga Pro 9 16IAH10 (`83L0`) | Added (Upstream) |
| **derekhilborn-sketch** | Yoga 740-15IML (`81TD`) | Added (Upstream) |
| **repinger** | IdeaPad Pro 5 14IRH8 (`83AL`) | Not Compatible |
| **Elsensee** | IdeaPad Slim 5 15ARP10 (`83J3`) | To explore |
| **fakasheh** | IdeaPad Slim 5 16AHP9 (`83DD`) | Not Compatible |
| **Magniquick** | Yoga Pro 7 14IAH10 (`83KF`) | Added (Upstream) |
| **Navon John Lukose** | Yoga Pro 7 14IAH10 (`83KF`) | Added (Upstream) |
| **kennysgithub** | Yoga 9 2-in-1 14ILL10 (`83LC`) | Added (Upstream) |
| **LI-JIA-EN** | Yoga 9 2-in-1 14ILL10 (`83LC`) | Added (Upstream) |
| **crabsgit** | Yoga 6 13ABR8 (`83B2`) | Not Compatible |
| **magnificar** | Yoga Slim 7 14IMH9 (`83GM`) | Not Compatible |
| **dels07** | IdeaPad Pro 5 14IMH9 (`83D2`) | Not Compatible |
| **均远** | Legion Y9000P IRX8 / Pro 5 16IRX8 (`82WK`) | Added (Upstream) |
