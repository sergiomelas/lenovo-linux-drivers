<p align="center">
  <img src="Media/Yogafan.png" alt="Yogafan — Lenovo Fan Home" width="100%">
</p>

# YOGAFAN: Lenovo Fan Home

**The Official Mainline Home of the `yogafan` Driver & Automated Upstream Kernel Deployment Toolchain for Debian**

> **Author & Maintainer:** Sergio Melas (`sergiomelas@gmail.com`) | © 2023–2026 | Released under GPL-2.0
>
> [![License: GPL v2](https://img.shields.io/badge/License-GPLv2-blue.svg)](https://www.gnu.org/licenses/old-licenses/gpl-2.0.en.html)
> [![Mainline Kernel: Linux 7.1+ / hwmon-next](https://img.shields.io/badge/Mainline_Kernel-Linux_7.1%2B_%7C_hwmon--next-brightgreen.svg)](Lenovo_Drivers/Commits/Yogafan/Current_in_Kernel/yogafan.c)
> [![Release: V1.5](https://img.shields.io/badge/Release-V1.5_%28Wave_1A_%2B_946_x86_DB%29-blue.svg)](#v15--2026-12-24)
> [![PSREF Database: 946 x86 Models](https://img.shields.io/badge/PSREF_Database-946_x86_Models-informational.svg)](Lenovo_Drivers/Prototype/PSREF/README.md)
> [![DSDT Archive: 20 Added • 42 Verified To Add](https://img.shields.io/badge/DSDT_Archive-20_Added_%E2%80%A2_42_To_Add-blueviolet.svg)](Lenovo_Drivers/Prototype/DSDT/README.md)
> [![Upstream Roadmap: Waves 1–3](https://img.shields.io/badge/Upstream_Roadmap-42_Models_Queued_%28Waves_1--3%29-orange.svg)](Lenovo_Drivers/ROADMAP.md)

---

## 📖 Documentation & Repository Index

**Quick Navigation:** [Upstream Roadmap](Lenovo_Drivers/ROADMAP.md) • [Contribute DSDT](#how-to-contribute-your-hardware) • [Quick Start (`yogafan.ko`)](#quick-start-build--install-only-the-yogafan-module-out-of-tree) • [Debian Kernel Builder](#debian-package-creation-from-upstream) • [Post-Install Guide](#lenovo-specific-post-installation-guide-updated-2026) • [References](#references) • [Changelog](#changelog)

### Repository Guides
- 🧭 [Upstream Roadmap & Hardware Verification Waves — 20 Added • 42 Queued (`ROADMAP.md`)](Lenovo_Drivers/ROADMAP.md)
- 🚀 [Upstream Patching, Rebase & `git send-email` Guide (`UPSTREAM_PATCH_GUIDE.md`)](Lenovo_Drivers/Commits/UPSTREAM_PATCH_GUIDE.md)
- ⚙️ [Out-of-Tree Module Toolchain — `Prepare.sh` / `Test.sh` / `Deploy.sh` (`Tools/Toolchain/README.md`)](Tools/Toolchain/README.md)
- 🤖 [Local Static Analysis & Official Sashiko AI Reviewer Guide — `checkpatch`, `sparse`, `smatch`, `sashiko` (`SASHIKO_HOWTO.md`)](Tools/SasHiko/SASHIKO_HOWTO.md)
- 🧰 [Kernel Development & Hot-Swap Commands Cheat-Sheet (`KERNEL_COMMANDS.md`)](Tools/Howtos/KERNEL_COMMANDS.md)
- 📦 [ACPI DSDT Archive & Extraction Guide — Linux & Windows (`DSDT/README.md`)](Lenovo_Drivers/Prototype/DSDT/README.md)
- 📊 [Lenovo PSREF Master Quirk Database — 946 x86 Models (`PSREF/README.md`)](Lenovo_Drivers/Prototype/PSREF/README.md)
- 🗺️ [Lenovo Fan Controller Quick ACPI Reference (`FAN_DATABASE_REFERENCE.md`)](Lenovo_Drivers/Prototype/FAN_DATABASE_REFERENCE.md)
- 🧩 [Related Drivers Selection — `yogafan` vs `lenovo-wmi-other` vs `thinkpad_acpi`](Lenovo_Drivers/Prototype/Related%20Drivers/README.md)
- 📬 [Linux Kernel Maintainer Contacts (`KERNEL_CONTACTS.md`)](Lenovo_Drivers/Prototype/KERNEL_CONTACTS.md)

---

## Community Call to Action: Help Map the Lenovo Portfolio!

### `yogafan` Driver Compatibility: ~400 Models Covered (~85% of Lenovo Consumer Hardware)

The open-source `yogafan` hardware abstraction layer maps Embedded Controller (EC) architectures across 11 major Lenovo hardware families released between 2011 and 2026 (Yoga, IdeaPad, ThinkPad, ThinkBook, Flex, V-Series, U-Series), with the mainline driver integrated upstream starting in Linux 7.1 (`drivers/hwmon/yogafan.c`).

> [!NOTE]
> **Legion & LOQ Owners:** Modern gaming platforms with Lenovo WMI fan interfaces are natively handled via the official `lenovo-wmi-other` WMI driver. Where EC tachometer registers are exposed without WMI conflict, `yogafan` provides direct hwmon monitoring.

### How to Contribute Your Hardware

> [!TIP]
> **Check the [Upstream Roadmap (`Lenovo_Drivers/ROADMAP.md`)](Lenovo_Drivers/ROADMAP.md) first!** We already have **20 models upstream (`hwmon-next`)** and **42 verified models queued across Waves 1–3**. If your laptop is already listed in Waves 1–3, you can help accelerate upstream submission by testing `yogafan.ko` locally and sharing your `dmidecode` + `sensors` output for a **`Tested-by:`** tag!

Every Lenovo line utilizes slightly different Embedded Controller (EC) offsets for thermal registers and fan telemetry. If your laptop is **not yet in the Roadmap**, help us safely map your device:

1. **Extract your DSDT binary table:**
   - **Linux (Debian / Ubuntu / Fedora):**
     ```bash
     sudo acpidump -n DSDT -b   # requires acpica-tools (or `sudo acpidump -b` for DSDT + SSDTs)
     ```
   - **Linux (Gentoo):**
     ```bash
     # Using sys-power/iasl (ACPICA):
     sudo acpidump -n DSDT -b   # or `sudo acpidump -b` for DSDT + SSDTs

     # Or using sys-power/pmtools:
     sudo acpidump-pmtools -b -t DSDT -o dsdt.dat
     ```
   - **Windows:** Run `acpidump.exe -n DSDT -b` (or `acpidump.exe -b`) via the portable Intel ACPICA tools.
2. **Collect system hardware strings:**
   - **Linux:**
     ```bash
     sudo dmidecode -s system-family
     sudo dmidecode -s system-product-name
     ```
   - **Windows (PowerShell):**
     ```powershell
     Get-CimInstance Win32_ComputerSystemProduct | Select-Object Version, Name
     ```
3. **Open a GitHub Issue:**
   - File an issue under `[DSDT Entry] <Your Laptop Model>` and attach your `dsdt.dat` along with your extracted Family and Product metadata.

**Need step-by-step help?** Follow the full Linux & Windows extraction and submission guide in [`Lenovo_Drivers/Prototype/DSDT/README.md`](Lenovo_Drivers/Prototype/DSDT/README.md).

*Heartfelt thanks to our community pioneers (**Phani Pavan Kambhampati**, **unlockxiaom**, **PenPenIsGod**) and all 28 contributors listed in the full [Hall of Fame (`DSDT/README.md`)](Lenovo_Drivers/Prototype/DSDT/README.md#hall-of-fame--contributors--dsdt-providers).*

---

> [!WARNING]
> **NEVER USE NON-OFFICIAL KERNELS, THIS COULD DAMAGE YOUR SYSTEM. Run instead officially distributed kernels.**
>
> We assume no responsibility for errors or omissions in the software or documentation available. In no event shall we be liable to you or any third parties for any special, punitive, incidental, indirect or consequential damages of any kind, or any damages whatsoever, including, without limitation, those resulting from loss of use, data or profits, and on any theory of liability, arising out of or in connection with the use of this software.

---

## Debian Package Creation from Upstream

These scripts install build dependencies, configure a kernel using your official Debian `.config`, apply desired kernel options, compile the kernel into `.deb` packages, and install them (if configured).

### Installation Instructions

1. Make the scripts executable and copy the desired script into the root directory of your downloaded kernel source tree.
2. Edit the top variables of the script if you want to customize options (autoinstall, custom modules, `PATCH_NAME`).
3. Run the script matching your workflow:

| Script | Description |
|---|---|
| `create-Kernel-From-Upstream.sh` | Download and prepare the latest upstream kernel |
| `auto_Compile.sh` | Compile a standard Debian kernel package (simplest build) |
| `auto_Compile_Rust.sh` | Compile a Debian kernel with Rust-for-Linux support |
| `auto_compile_rust_lenovo.sh` | Rust + AMD Zen 3 + exact `82N7` hardware switches (NVMe, I2C-HID, xHCI/UCSI, MT7921E/BT, ALC287 + ACP3x/DMIC) — vanilla upstream-compliant build |
| `auto_compile_rust_lenovo_drivers.sh` | Rust + AMD/Lenovo `82N7` hardware switches + `yogafan` injected directly from source via `Lenovo_Drivers/yogafan.c` symlink |
| `auto_compile_rust_lenovo_patch.sh` | Rust + AMD/Lenovo `82N7` hardware switches + single or multi-patch injection via `Lenovo_Drivers/Current-diff` (`hwmon-next` / `7.4+`) or `Lenovo_Drivers/Current-full` (legacy `< 7.1` kernels without `yogafan`, with auto `Kconfig`/`Makefile` registration) |

4. Three `.deb` packages are generated in the parent directory:
   - `linux-headers-<version>.deb`
   - `linux-image-<version>.deb`
   - `linux-libc-dev_<version>.deb`
5. Install the generated packages (if not auto-installed by the script) and reboot:
   ```bash
   sudo apt-get install ./linux-headers-*.deb ./linux-image-*.deb ./linux-libc-dev_*.deb
   ```

### Removal Instructions

1. Boot into a different kernel and list installed kernel packages:
   ```bash
   dpkg --list | grep -Ei --color 'linux-image|linux-headers|linux-libc'
   ```
2. If downgrading, restore the previous `linux-libc-dev` (keep old `.deb` files):
   ```bash
   sudo apt-get install ./linux-libc-dev_<prev-ver>_amd64.deb
   ```
3. Purge unwanted kernel packages and remove leftover `/lib/modules/` directories:
   ```bash
   sudo apt-get --purge remove linux-image-<ver> linux-headers-<ver>
   modulestr=$(dpkg -S /lib/modules/* 2>&1 | grep "no path found matching pattern" | awk '{ print $NF }' | tr "\n" " ")
   sudo rm -r $modulestr
   sudo update-grub
   ```
4. To prevent/restore automatic Debian meta-package kernel updates:
   ```bash
   # Disable auto-update meta-packages:
   sudo apt-get --purge remove linux-image-amd64 linux-headers-amd64

   # Restore auto-update meta-packages:
   sudo apt-get install linux-image-amd64 linux-headers-amd64 linux-libc-dev
   ```

---

## Automated Developer Toolchain & Compilation Utilities

This repository includes an automated toolkit for building, testing, and validating out-of-tree kernel modules, upstream patch series, and Debian kernel packages.

### Core Development Tools (`Tools/` & Root)

```text
├── Lenovo_Drivers/
│   ├── Commits/UPSTREAM_PATCH_GUIDE.md        # Official upstream rebase, multi-patch & git send-email guide
│   ├── Commits/Yogafan/Next_in_Kernel/
│   │   ├── diff/                              # Multi-patch series (0000-cover-letter + 0001..N) for hwmon-next / 7.1+
│   │   ├── full/                              # Standalone full patch for legacy 6.x / 7.0 kernels
│   │   ├── yogafan.c & yogafan.rst            # Current development driver & kernel documentation
│   ├── Current-diff -> Commits/Yogafan/Next_in_Kernel/diff
│   ├── Current-full -> Commits/Yogafan/Next_in_Kernel/full
│   └── Prototype/
│       ├── DSDT/                              # Verified ACPI DSDT archive (_Added, _To add, _To explore, _Not Compatible)
│       ├── PSREF/yogafan_v3_quirks_database.ods
│       ├── FAN_DATABASE_REFERENCE.md
│       └── KERNEL_CONTACTS.md
└── Tools/
    ├── Howtos/KERNEL_COMMANDS.md              # Kernel development & module hot-swap cheat-sheet
    ├── SasHiko/SASHIKO_HOWTO.md               # Local static analysis (checkpatch/sparse/smatch) & Sashiko AI guide
    ├── Toolchain/                             # Out-of-tree Prepare.sh / Test.sh / Deploy.sh triplet
    └── Utilities/
        ├── compilation progress.sh            # Real-time kernel build monitor + Active Thermal PI Controller (PLC faceplate)
        └── run_sashiko_local.sh               # Local checkpatch + sparse + smatch + Sashiko AI runner
```

### Quick Start: Build & Install Only the `yogafan` Module (Out-of-Tree)

If you want to compile and test `yogafan.ko` on your running Linux kernel without rebuilding the entire kernel:

```bash
# 1. Install kernel headers and build tools (Debian / Ubuntu)
sudo apt update && sudo apt install -y build-essential linux-headers-$(uname -r) lm-sensors

# 2. Clone the repository and enter the out-of-tree toolchain
git clone https://github.com/sergiomelas/lenovo-linux-drivers.git
cd lenovo-linux-drivers/Tools/Toolchain

# 3. Stage, compile & hot-swap test, then deploy permanently
./Prepare.sh
./Test.sh
./Deploy.sh
```

> [!NOTE]
> `Next_in_Kernel/yogafan.c` targets Linux `6.19+` / `7.x` (`devm_kzalloc_obj`). For older `6.x` kernels (e.g. `6.12` / `6.18`), use the legacy patch in [`Lenovo_Drivers/Commits/Yogafan/Next_in_Kernel/full/`](Lenovo_Drivers/Commits/Yogafan/Next_in_Kernel/full/) which uses `devm_kzalloc`.

### Local Module Build Triplet (`Tools/Toolchain/` Directory)

1. **Step 1 — Workspace Staging:**
   ```bash
   cd Tools/Toolchain && ./Prepare.sh
   ```
   Purges local build caches, stages driver source flat into `src/`, and generates an out-of-tree `Makefile` mapped to your running kernel.
2. **Step 2 — Live Memory Hot-Swapping:**
   ```bash
   ./Test.sh
   ```
   Compiles the module, performs warm `rmmod`/`insmod` hot-swap via `sudo -E`, and dumps live `sensors` and `dmesg` telemetry.
3. **Step 3 — Production Deployment & Initramfs Sync:**
   ```bash
   ./Deploy.sh
   ```
   Installs the module into `/lib/modules/$(uname -r)/kernel/drivers/hwmon/`, compresses with `xz --check=crc32`, runs `depmod`, and rebuilds initramfs.

### Kernel Compilation Monitor & Active Thermal PI Controller (`Tools/Utilities/compilation progress.sh`)

Built for long Debian kernel builds on thin-and-light laptops, [`Tools/Utilities/compilation progress.sh`](Tools/Utilities/compilation%20progress.sh) pairs a flicker-free **1 s zero-I/O telemetry dashboard** (decoupled from a 30 s single-pass object-tree scan) with an optional **Active Thermal PI Controller** modeled after a standard industrial PLC faceplate:

- **Live Build & Hardware Telemetry:** Displays `Kernel Target` (`version`/`-rc`/`LOCALVERSION`, `CC`/`ThinLTO`/`FullLTO`, `Rust: ON/OFF`), blended ETA, active phase (`COMPILING`, `RUSTC / BINDGEN`, `FINAL LINKING`, `PACKAGING .DEB`), desktop notification + `.deb` sizes on completion, and 5 aligned hardware bars (`CPU Load`, `CPU Freq` scaled to true hardware boost max, `RAM`, `CPU Temp` with `Peak`, and `yogafan` RPM).
- **Active Thermal PI Controller (Positive-Feedback AWU — ISA / IEEE Standard):**
  - Implements a pure PI loop with **External Reset Feedback Anti-Windup** (`TFI(s) = 1 / (Ti·s + 1)`), exact Zero-Order Hold lag discretization (`ERF = ERF·exp(-Ts/Ti) + MV·(1 - exp(-Ts/Ti))`), and bumpless transfer (`K = 1.5 %/°C`, `Ti = 10.0 s`, `Ts = 1 s`, default `SP = 80°C`, adjustable live with `←`/`→` or `-`/`+` in `65..95°C`).
  - After the ASCII splash, prompts for `sudo` to automatically switch the laptop to `performance` + `boost=1` (maximum fan cooling and full frequency envelope) while smoothly capping `scaling_max_freq` via `MV (0–100%)` to hold `SP` without thermal throttling.
  - Automatically restores the original power profile, boost state, and `scaling_max_freq` on exit (`q`, `Ctrl+C`, or `.deb` completion). Declining `sudo` (or passing `--no-pid`) runs in pure read-only monitor mode.

```bash
cd linux-7.4/linux-7.4
../../Tools/Utilities/"compilation progress.sh"           # Active Thermal PI (default SP=80°C)
../../Tools/Utilities/"compilation progress.sh" --pid 85  # Custom Setpoint (65..95°C)
../../Tools/Utilities/"compilation progress.sh" --no-pid  # Read-only monitor (no sudo)
```

```text
========================================================================================
[CPU Temperature PI controller with AWU]  K=1.5 Ti=10.0s
PID SP (Target):  [■■■■■■■■■■■■■■■■----]  80.0°C | Mode: AUTO (←/→ 65..95°C)
PID PV (Actual):  [■■■■■■■■■■■■■■■■----]  80.0°C | Err: +0.0°C (Peak: 80.4°C)
PID MV (Output):  [■■■-----------------]  17.6%  | [0..100%] ↔ [1.20..4.51 GHz]
========================================================================================
```

---

## Lenovo-Specific Post-Installation Guide (Updated 2026)

### 1. Universal Fan & Sensor Support (`yogafan`)

The `yogafan` driver provides smooth, physically consistent fan RPM monitoring using a passive **RLLag (Rate-Limited Lag)** filter:

- **Slew-Rate Limiting:** Capped at 1500 RPM/s to match physical fan motor inertia.
- **Suspend Safety:** Uses `ktime_get_boottime()` for accurate delta calculation and automatic reset across system suspend/resume.
- **Precision:** 12-bit fixed-point integer math for 1-RPM step resolution with zero background polling threads.
- **Hardware Identification (DMI Quirk Table):**
  - **8-bit EC (Multiplier 100):** Yoga, IdeaPad, Slim, Flex, selected Legion/LOQ models.
  - **16-bit EC (Multiplier 1):** High-resolution dual-fan Legion, LOQ, Yoga Pro/Slim models.

#### Supported Hardware Families
- **Yoga Series:** Yoga 14cACN (`82N7`), Yoga 740-15IML (`81TD`), Yoga 730-15IWL (`81JS`), Yoga 7 16ARP8 (`83BS`), Yoga 7 16IAH7 (`82UF`), Yoga Pro 7 (`83E2`, `83KF`), Yoga Pro 9 (`83DN`, `83L0`), Yoga Slim 7 (`82A2`/`82A3`, `83HM`), Yoga 710/720/510/3/2/11s.
- **IdeaPad Series:** IdeaPad 3 (`82KU`, `82KR`), IdeaPad 5 (`81YM`, `82FG`, `81YQ`), IdeaPad 500S/510S/710S/Y580.
- **Legion & LOQ Series:** Legion Pro 7 16AFR10H (`83RU`, 3 fans), Legion Pro 7 16IAX10H (`83F5`, 3 fans), Legion 7 16ACHg6 (`82N6`), Legion Slim 5 14APH8 (`82Y5`), Legion 5/7i, LOQ 15IAX9 (`83GS`), XiaoXin Pro 13ARE.
- **Flex, ThinkBook, V-Series & U-Series:** Flex 5 (`81X1`), ThinkBook G6 (`83AK`), V-Series, U-Series.

> [!TIP]
> The driver is automatically loaded at boot via DMI matching (`MODULE_DEVICE_TABLE`). If you previously created `/etc/modules-load.d/yogafan.conf`, remove it with `sudo rm /etc/modules-load.d/yogafan.conf`.

#### Verification
```bash
sensors
# Look for 'yogafan-isa-0000'. If values are missing in KDE Plasma, run:
killall ksystemstats
```

### 2. Power Profile Integration (AMD P-State EPP)

```bash
sudo apt update && sudo apt install power-profiles-daemon
sudo systemctl enable --now power-profiles-daemon
```
Verify active driver & EPP hint:
```bash
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver                  # amd-pstate-epp
cat /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference   # EPP hint
```

### 3. Advanced Fixes (Sleep & ACPI Resources)

If `sensors` shows `0 RPM` while the fan is visibly spinning due to an ACPI resource conflict:
1. Edit `/etc/default/grub` and add `acpi_enforce_resources=lax` to `GRUB_CMDLINE_LINUX_DEFAULT`.
2. Run `sudo update-grub` and reboot.

---

## References

1. **ACPI Specification (Field Objects):** https://uefi.org/specs/ACPI/6.5/05_ACPI_Software_Programming_Model.html#field-objects
2. **NBFC Projects:** https://github.com/hirschmann/nbfc/tree/master/Configs
3. **Linux Kernel Timekeeping API:** https://www.kernel.org/doc/html/latest/core-api/timekeeping.html
4. **Lenovo IdeaPad Laptop Driver:** https://github.com/torvalds/linux/blob/master/drivers/platform/x86/lenovo/ideapad-laptop.c
5. **Yogafan Community Support & DSDT Collection:** https://github.com/sergiomelas/lenovo-linux-drivers
6. **IEC 61508 / IEC 61511:** https://www.iec.ch/functional-safety
7. **ISA/IEC 62443:** https://www.isa.org/isa99
8. **Lenovo WMI Other Driver:** https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/tree/drivers/platform/x86/lenovo/wmi-other.c
9. **Lenovo Product Specifications Reference (PSREF):** https://psref.lenovo.com/

---

## Changelog

### V1.5 — 2026-12-24
- **Upstream Mainline Sync (`hwmon-next` `cc8579924` / Linux `v7.4` & `v7.5-rc1`):**
  - Synced `Current_in_Kernel/`, `Next_in_Kernel/`, and `linux-guenter-last` to `hwmon-for-v7.5-rc1` (`cc8579924`), incorporating the merged V1.4 2-patch series, `Yoga 9 2-in-1 14ILL10 (83LC)`, and Linux `v7.4` commit `50c9c7edca13` (dropping the phantom second fan on `IdeaPad 3 15ALC6 Ub / 82KU`).
  - Added full `lore.kernel.org` archive (`Comments/5..10`) and created [`archive/UPSTREAM_Accepted_in_Kernel_2026_12_19/`](Lenovo_Drivers/Commits/Yogafan/archive/UPSTREAM_Accepted_in_Kernel_2026_12_19/) while preserving `2026_11_28` intact.
- **Wave 1A `hwmon-next` 2-Patch Series & Legacy `6.x` Full Patch (Prepared in `Next_in_Kernel/`):**
  - **Patch 1/2 (`0001`):** Drops the nonexistent second fan (`FA2S`) on `Lenovo Yoga 7 16ARP8 (83BS)` (`Fixes: 9c110a467686`), switching it to `yoga_8bit_fans_cfg` per Lenovo's Hardware Maintenance Manual.
  - **Patch 2/2 (`0002`):** Adds 5 dual-fan Lenovo LOQ and Legion gaming platforms (6 `DMI_PRODUCT_FAMILY` entries: `LOQ 15IRH8 (82XV)`, `Legion 5 15ARH05H (82B1)`, `Legion 5 Pro 16ACH6 (82JS)`, `Legion Pro 5 16ARX8 (82WM)`, `Legion R9000P ARX8 (82WM)`, and `Legion 7 15ASH11 (83V9)`), reusing existing `yogafan_config` structs with zero new structs, and updates the `Documentation/hwmon/yogafan.rst` Hall of Fame with all DSDT/patch contributors.
  - **Legacy `6.x` Full Patch (`Next_in_Kernel/full/0001-hwmon-yogafan-full-v1.5.patch`):** Standalone driver + documentation patch using `devm_kzalloc` for Linux `6.x` compatibility, dry-run verified against `linux-6.18.21`.
- **Anti-Phantom-Fan Hardware Audit & Master Database Update ([`yogafan_v3_quirks_database.ods`](Lenovo_Drivers/Prototype/PSREF/yogafan_v3_quirks_database.ods)):**
  - Audited all multi-fan entries against official Lenovo Hardware Maintenance Manuals (HMMs) and hardware teardowns: reclassified `IdeaPad 330-15IGM (81D1)` as `N/A (Fanless)` / `Not Compatible` (moved to `DSDT/_Not Compatible/`), dropped phantom 2nd EC fields (`FA2S`/`ERPM`) on 14 confirmed single-fan consumer models, and dropped the phantom 3rd EC field (`FASF`) on `Legion 7 15ASH11 (83V9)`, recording full source traceability in Col `T`.
  - Integrated GitHub Issues `#28` (`Yoga Slim 7 14IMH9 / 83GM` → `_Not Compatible/` after full 26-SSDT audit: `H_EC` absent, `Q_EC` without ACPI fan fields) and `#29` (`IdeaPad Pro 5 14IMH9 / 83D2` → `_Not Compatible/`, `Q_EC` without ACPI fan fields / ITE IT5571 I2EC-only), plus direct upstream patch `Legion Pro 5 16IRX8 / Y9000P IRX8 (82WK)` (`Added`).
  - Updated database totals to **946 pure x86 models** (`21 Added` • `42 To add` • `288 Not Compatible` • `1 To explore` • `0` formula errors • `0` non-clickable URLs) and **`100` audited DSDT entries** (all standardized with `(MTM)` folder suffixes).
- **Documentation, Build Scripts & Monitor Updates:**
  - Upgraded all 6 root kernel build scripts (`auto_compile*.sh` and `create-Kernel-From-Upstream.sh`) with `LOCALVERSION=""`, `BUILD_MARKER`, and `make -s kernelrelease` for generic, failure-proof `.deb` naming and installation across `-rc`, stable, Git, and legacy `6.x` trees.
  - Updated all 5 Rust-enabled build scripts (`auto_compile_rust*.sh` and `create-Kernel-From-Upstream.sh`) with version-aware toolchain auto-selection: modern `7.x+` kernels use `LLVM=1` (Clang + ThinLTO) and modern `softfloat` target probing (`rustc >= 1.98` / `1.99.1` with `RUSTC_BOOTSTRAP=1 -Z unstable-options`) to enable `CONFIG_RUST` + DRM Panic QR code cleanly, while legacy `< 7.x` kernels without Rust automatically fall back to pure-C **GCC + GNU `ld`** (`CONFIG_LTO_NONE=y`), avoiding the `ld.lld 23+` `.rela` compressed boot linker error on `6.18.x`.
  - Overhauled [`Tools/Utilities/compilation progress.sh`](Tools/Utilities/compilation%20progress.sh): fixed mid-build target/ETA estimation (blended cumulative + recent velocity), decoupled **1 s zero-I/O live telemetry** from a **30 s single-pass object-tree scan** (`90%+` less I/O), added `CC`/`LTO`/`Rust` header, `CPU Freq Bar` (true hardware boost max), `Peak Temp`, full phase detection (`RUSTC / BINDGEN`, `FINAL LINKING`, throttled `PACKAGING .DEB`), KDE completion notification, and an **Active Thermal PI Controller** (classical ISA/IEEE Positive-Feedback AWU with exact ZOH lag, bumpless transfer, auto `performance` + `boost=1` with guaranteed restore on exit, and a 3-bar `SP`/`PV`/`MV` PLC faceplate).
  - Added explicit `82N7` hardware Kconfig switches across `auto_compile_rust_lenovo*.sh` (built-in NVMe, xHCI USB 3.1, I2C-HID touchpad; modular Type-C/UCSI dock, MediaTek MT7921E Wi-Fi/BT, and cross-version `<7.x`/`7.x` Realtek ALC287 + AMD ACP3x/DMIC audio).
  - Upgraded [`Tools/Utilities/run_sashiko_local.sh`](Tools/Utilities/run_sashiko_local.sh) and consolidated static analysis docs into [`Tools/SasHiko/SASHIKO_HOWTO.md`](Tools/SasHiko/SASHIKO_HOWTO.md) (one-command 4-gate runner: silent API key loading, temporary `hwmon-next` git branch with automatic `EXIT` cleanup, `checkpatch --strict --codespell`, `sparse W=1` + `smatch` with matching `LLVM=1`, and full multi-stage `sashiko review --effort dynamic`).
  - Restructured [`Lenovo_Drivers/ROADMAP.md`](Lenovo_Drivers/ROADMAP.md) into small, zero-phantom-fan-risk waves (`Wave 1A`–`Wave 3`), added the Anti-Phantom-Fan verification rule to [`Prototype/DSDT/README.md`](Lenovo_Drivers/Prototype/DSDT/README.md), and fixed `acpidump -n DSDT -b` / Windows `acpidump.exe` extraction commands across all guides.

### V1.4 — 2026-11-27
- **Upstream `hwmon-next` 2-Patch Series (Anchored on `12c53b6b6`, Live-Verified on `7.4.0-rc4-yoga-amd64+`):**
  - **Patch 1/2 (`0001`):** Expanded `struct yogafan_config.paths` from `2` to `MAX_FANS` (`8`) and added 3rd fan tachometer (`FASF`, EC offset `0x04`) support for `Legion Pro 7 16AFR10H (83RU)`.
  - **Patch 2/2 (`0002`):** Added 9 user-reported Lenovo laptops (`IdeaPad 3 15ADA6 (82KR)`, `IdeaPad 5 15ARE05 (81YQ)`, `Legion 7 16ACHg6 (82N6)`, `Legion Slim 5 14APH8 (82Y5)`, `Legion Pro 7 16IAX10H (83F5, 3 fans)`, `Yoga 7 16IAH7 (82UF)`, `YOGA 730-15IWL (81JS, ERPM)`, `Yoga Slim 7 15ILL9 (83HM, 16-bit x1)`, `Yoga Pro 9 16IAH10 (83L0, H_EC 16-bit x1)`) reusing existing `yogafan_config` structs wherever identical, plus full `Documentation/hwmon/yogafan.rst` table and contributor updates.
  - **Upstream Conflict & Static Quality Gate:** Realigned insertion points for zero-fuzz, zero-conflict merge with Navon John Lukose's `83KF` fix (`hwmon` fixes) and KuwaLee's `83LC` patch on `lore.kernel.org`; verified `checkpatch.pl --strict --codespell` (`0` errors / `0` warnings / `0` checks), `sparse C=1 CF="-Wbitwise -Wnon-pointer-null" W=1` (`0` warnings), `make W=1 drivers/hwmon/yogafan.ko` (`0` warnings), and `SPHINXDIRS=hwmon make htmldocs` (`0` warnings).
  - **Live Hardware Qualification:** Compiled, installed, and booted `7.4.0-rc4-yoga-amd64+` on Lenovo Yoga 14cACN (`82N7`) with `yogafan` loaded in-tree (`yogafan-isa-0000` reporting live smoothed RPM).
- **Master PSREF Quirk Database Overhaul ([`yogafan_v3_quirks_database.ods`](Lenovo_Drivers/Prototype/PSREF/yogafan_v3_quirks_database.ods)):**
  - Cleaned database to **929 pure x86 Lenovo models** across 8 product tabs + `Head` + `Notes` (removed 50 ChromeOS `cros_ec` rows and 5 Qualcomm/ARM rows, fixed duplicate rows and year/MT typos).
  - Repaired **233+ broken PSREF links** and backfilled missing Machine Types (`DMI_PRODUCT_NAME`) from local PSREF sheets.
  - Upgraded uniform schema (`A..W`): split ACPI paths into 5 dedicated plain-ACPI columns (`M..Q`), normalized integer `Slew_time_s` (`ceil`), added `Source of Paths` (Col `T`), `DSDT Status` filter column (Col `W`: `Added` / `To add` / `To explore` / `Not Compatible`), and documented physics scaling (`Yoga 7 14ACN6` 85 mm FOPTD reference) + status definitions in `Notes`.
- **DSDT Firmware Archive Expansion ([`Lenovo_Drivers/Prototype/DSDT/`](Lenovo_Drivers/Prototype/DSDT/)):**
  - Audited and classified all **16 pending GitHub DSDT issues** (`#10`–`#27`).
  - Imported, cleaned (pruned 1,230 irrelevant SSDTs), decompiled, and forensically classified **38 consumer Lenovo DSDTs from `linuxhw/ACPI`** (`+31` verified EC tachometers in `_To add/`, `+7` in `_Not Compatible/`).
  - Archive totals: **`10`** in `_Added/`, **`42`** in `_To add/`, **`11`** in `_Not Compatible/`, **`2`** in `_To explore/`.
- **Build Automation, Legacy `6.x` Support & Repository Modernization:**
  - Split `Next_in_Kernel/` into dedicated `diff/` (`0000-cover-letter` + `0001..N` for `hwmon-next` / `7.1+`) and `full/` (standalone legacy patch using `devm_kzalloc` for Linux `6.x` / `6.18.21`), wired to folder symlinks `Lenovo_Drivers/Current-diff` and `Lenovo_Drivers/Current-full`.
  - Upgraded [`auto_compile_rust_lenovo_patch.sh`](auto_compile_rust_lenovo_patch.sh) for single-patch, symlink, and multi-patch directory support (auto-skips `0000-cover-letter.patch` and already-applied patches, and auto-registers `Kconfig`/`Makefile` on legacy kernels when missing).
  - Fixed hardcoded paths in `Tools/Toolchain/{Prepare,Test,Deploy}.sh` so out-of-tree compilation works out of the box on any machine.
  - Added `.gitignore` (protecting local kernel trees, `.tar.gz`, PDFs, and `Tools/SasHiko/Key/`), converted all 11 documentation guides from `.txt` to contextual GitHub-Flavored Markdown (`.md`) with `Media/Yogafan.png` banner, and documented official Rust `sashiko v0.9.5` in [`Tools/SasHiko/SASHIKO_HOWTO.md`](Tools/SasHiko/SASHIKO_HOWTO.md).

### V1.3 — 2026-09-11
- **Mainline Documentation & Model Integration (`tag: V1.3`):**
  - Merged upstream documentation and driver updates into the mainline Linux kernel, adding full support for `IdeaPad 3 15ALC6 Ub (82KU)` and `Yoga 740-15IML (81TD)`.
  - Polished `Documentation/hwmon/yogafan.rst` reStructuredText table alignment, column boundaries, and device naming strings (`v3`/`v4` accepted by Guenter Roeck on `linux-hwmon`).
  - Reorganized `Commits/Yogafan/` into `Current_in_Kernel/`, `Next_in_Kernel/`, and `archive/`, and updated community DSDT contributor credits.

### V1.2 — 2026-08-06
- **Enhanced Platform Identification & Quirk Validation (`tag: V1.2`):**
  - Refined DMI platform identification mechanisms and broadened fallback tolerances across Lenovo Yoga, IdeaPad, and Legion models (`Yoga Pro 9 16IMH9 (83DN)`, `Yoga 7 16ARP8 (83BS)`, `LOQ 15IAX9 (83GS)`, `Legion Pro 7 16AFR10H (83RU)`, `XiaoXinPro-13ARE 2020`).
  - Validated thermal control loops and DSDT trace mappings against real-world GitHub user hardware telemetry and lore reviews (`sashiko-bot` & Guenter Roeck).
  - Cleaned legacy rejected commit archives and consolidated DSDT submissions.

### V1.1 — 2026-06-27
- **Third Upstream Submission Wave (`Part 3 / Create_next`):**
  - Reset development pipeline onto the stable mainline V11 Part 1 baseline while preserving the full PSREF hardware database (`yogafan_v3_quirks_database.ods`).
  - Achieved clean patch application and synchronization across both `hwmon-next` and Linux `7.1.1`.
  - Introduced the automated local out-of-tree driver triplet (`Tools/Toolchain/{Prepare,Test,Deploy}.sh`) and structured the DSDT hardware archive (`Lenovo_Drivers/Prototype/DSDT/`).

### V1.0 — 2026-04-28
- **Yogafan V3 (Part 2) Research & HAL Expansion:**
  - Researched `N_max`/`R_max` discrete EC logic (Yoga 710/510, IdeaPad 500S/U31), `FAN0`/`FA2S` path mapping (ThinkBook G6, IdeaPad 5, Flex 5, LOQ), 32-bit `div64_s64` safety, and WMI coexistence GUID detection for modern Legion/LOQ platforms.

### V0.9 — 2026-04-01
- **Refactored `yogafan` v12:**
  - Added Register `0x06` architecture and `FAN0` ACPI path mapping; excluded non-RPM reporting configs to keep strict `hwmon` compliance.

### V0.8 — 2026-04-01
- **MAJOR MILESTONE — Upstream Mainline Acceptance (`linux-next` / Linux `7.1`):**
  - `yogafan` V11 accepted upstream into Guenter Roeck's `hwmon-next` tree (`100 ms` `MIN_SAMPLING`, fixed-point RLLag filter, `ktime_get_boottime()` suspend safety, DMI-driven `platform_device` probing, 0-day robot clean).

### V0.7 — 2026-03-25
- **RLLag Filter, S3 Sleep & KDE Plasma 6 Integration:**
  - Implemented 100 ms fixed-point RLLag inertia filter, S3 sleep DSTS handling, multi-fan `FA2S`/`FAN0` support, and Debian `.deb` build script naming fixes.

### V0.6 — 2026-03-14
- Created initial standalone Linux kernel driver module for `yogafan`.

### V0.5 — 2026-02-08
- Added kernel name personalization, Rust DRM Panic QR BSOD, AMD Zen 3 / Lenovo Yoga 14cACN optimizations, automatic Debian `.config` detection, and stripped debug `.deb` packaging.

### V0.4 — 2025-05-01
- Build script bugfixes.

### V0.3 — 2025-04-27
- Integrated Rust-for-Linux abstraction layers and LLVM/Clang ThinLTO toolchain support.

### V0.2 — 2024-07-21
- First public release with expanded automated Debian kernel build features.

### V0.1 — 2021-12-28
- Initial personal kernel build script release.
