# `yogafan` Upstream Roadmap & Hardware Verification Waves
> **Author & Maintainer:** Sergio Melas (`sergiomelas@gmail.com`) | **Target Tree:** `groeck/linux-staging` (`hwmon-next`)
> **Master Database:** [`Prototype/PSREF/yogafan_v3_quirks_database.ods`](Prototype/PSREF/yogafan_v3_quirks_database.ods) (`945` x86 models • `20` Added • `43` Verified To Add • `98` DSDT dumps)

---
## Why Staged Upstream Waves?
To keep upstream Linux kernel reviews fast, clean, and regression-free on `linux-hwmon`, verified models from our DSDT archive are submitted to `hwmon-next` in focused **architectural waves** (~10–15 models per batch) rather than a single monolithic patch.

> [!TIP]
> **Own one of the laptops listed in Wave 1–3 below?** Help speed up mainline inclusion! Build the driver via [`Tools/Toolchain/`](../Tools/Toolchain/README.md), verify `sensors` RPM output on your machine, and open or comment on a GitHub Issue with your `dmidecode` output so we can include your **`Tested-by:`** tag in the upstream submission.

---
## Already Upstream (`hwmon-next` / Linux 7.1–7.5) — 20 Specific Models + 3 Generic Fallbacks
| Family | Model | Machine Type | Fans | Scale | ACPI Path(s) |
| :--- | :--- | :---: | :---: | :---: | :--- |
| Ideapad | IdeaPad 3 15ADA6 | `82KR` | 1 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` |
| Ideapad | IdeaPad 3 15ALC6 | `82KU` | 1 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FAN0` |
| Ideapad | IdeaPad 3 15ALC6 Ub | `82KU` | 2 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Ideapad | IdeaPad 5 15ARE05 | `81YQ` | 1 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` |
| Ideapad | XiaoXinPro-13ARE 2020 | `82DM` | 2 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Legion | Legion 7 16ACHg6 | `82N6` | 2 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Legion | Legion Slim 5 14APH8 | `82Y5` | 2 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Legion | Legion Pro 7 16AFR10H | `83RU` | 3 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` / `\_SB.PCI0.LPC0.EC0.FASF` |
| Legion | Legion Pro 7 16IAX10H | `83F5` | 3 | 8-bit ×100 | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` / `\_SB.PC00.LPCB.EC0.FASF` |
| Yoga | Yoga 7 14ACN6 | `82N7` | 1 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` |
| Yoga | Yoga 7 16ARP8 | `83BS` | 2 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Yoga | Yoga 7 16IAH7 | `82UF` | 2 | 8-bit ×100 | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Yoga | Yoga 730-15IWL | `81JS` | 1 | 8-bit ×100 | `\_SB.PCI0.LPCB.EC0.ERPM` |
| Yoga | Yoga C740-15IML | `81TD` | 1 | 8-bit ×100 | `\_SB.PCI0.LPCB.EC0.FANS` |
| Yoga | Yoga Pro 7 14IAH10 | `83KF` | 2 | 8-bit ×100 | `\_SB.PC00.LPCB.EC0.FA1S` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Yoga | Yoga Pro 9 16IMH9 | `83DN` | 2 | 8-bit ×100 | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Yoga | Yoga 9 2-in-1 14ILL10 | `83LC` | 2 | 8-bit ×100 | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Yoga | Yoga Pro 9 16IAH10 | `83L0` | 2 | 16-bit ×1 | `\_SB.PC00.LPCB.H_EC.FANS` / `\_SB.PC00.LPCB.H_EC.FA2S` |
| Yoga | Yoga Slim 7 15ILL9 | `83HM` | 2 | 16-bit ×1 | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| LOQ | LOQ 15IAX9 | `83GS` | 2 | 8-bit ×100 | `\_SB.PC00.LPCB.EC0.FA1S` / `\_SB.PC00.LPCB.EC0.FA2S` |

---

## Wave 1A — Existing Config Reuse: `PCI0.LPC0.EC0` Dual/Triple-Fan (12 Verified Models, Zero New Structs)
First half of the zero-new-struct wave: **12 AMD/LPC0 models** reusing `xiaoxin_8bit_dual_cfg` (11×) and `legion_8bit_triple_cfg` (1×). Keeping each submission at ~12 models allows quick feedback and easy course-correction on `linux-hwmon`.

| Family | Model | Machine Type | Fans | Reused Config | ACPI Path(s) |
| :--- | :--- | :---: | :---: | :--- | :--- |
| Ideapad | IdeaPad 5 15ALC05 | `82LN` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Ideapad | IdeaPad Slim 3 15ABR8 | `82XM` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Ideapad | XiaoXin-15ARE 2020 | `81YR` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Ideapad | IdeaPad Slim 3 15AMN8 | `82XQ` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Legion | Legion 5 15ARH05H | `82B1` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Legion | Legion 5 Pro 16ACH6 | `82JS` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Legion | Legion R9000P ARX8 | `82WM` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Legion | Legion 7 15ASH11 | `83V9` | 3 | `legion_8bit_triple_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` / `\_SB.PCI0.LPC0.EC0.FASF` |
| Yoga | Yoga 7 14ARB7 | `82QF` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Yoga | Yoga Slim 7 14APU8 | `83AA` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Lenovo | Lenovo Slim 7 ProX 14ARH7 | `82V2` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |
| Lenovo | Lenovo V15 G3 ABA | `82TV` | 2 | `xiaoxin_8bit_dual_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` / `\_SB.PCI0.LPC0.EC0.FA2S` |

---

## Wave 1B — Existing Config Reuse: `PC00.LPCB` & Single-Fan (12 Verified Models, Zero New Structs)
Second half of the zero-new-struct wave: **12 Intel `PC00.LPCB` & single-fan models** reusing `yoga_pro_83dn_cfg`, `loq_15iax9_8bit_dual_cfg`, `yoga_8bit_fans_cfg`, `yoga_8bit_erpm_cfg`, `yoga_pc00_16bit_dual_cfg`, and `yoga_pc00_hec_16bit_dual_cfg`.

| Family | Model | Machine Type | Fans | Reused Config | ACPI Path(s) |
| :--- | :--- | :---: | :---: | :--- | :--- |
| Ideapad | IdeaPad 1 15IAU7 | `82QD` | 2 | `yoga_pro_83dn_cfg` | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Ideapad | Ideapad 320S-15IKB | `81BQ/80X5` | 1 | `yoga_8bit_erpm_cfg` | `\_SB.PCI0.LPCB.EC0.ERPM` |
| Ideapad | IdeaPad U510 / Yoga 13 | `20191` | 1 | `yoga_8bit_fans_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` |
| Ideapad | Ideapad S145-15AST | `81N3` | 1 | `yoga_8bit_fans_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` |
| Legion | Legion 5 Pro 16ITH6 | `82JF` | 2 | `yoga_pro_83dn_cfg` | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Legion | Legion 7 16IAX7 | `82TD` | 2 | `yoga_pc00_16bit_dual_cfg` | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Legion | Legion Pro 7 16IRX8H | `82WQ` | 2 | `yoga_pro_83dn_cfg` | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Yoga | Yoga Pro 7 14IMH9 | `83E2` | 2 | `loq_15iax9_8bit_dual_cfg` | `\_SB.PC00.LPCB.EC0.FA1S` / `\_SB.PC00.LPCB.EC0.FA2S` |
| Yoga | Yoga Slim 7 ProX 14IAH7 | `82TK` | 2 | `yoga_pc00_hec_16bit_dual_cfg` | `\_SB.PC00.LPCB.H_EC.FANS` / `\_SB.PC00.LPCB.H_EC.FA2S` |
| Lenovo | Lenovo 13w Yoga | `82S1/82S2` | 1 | `yoga_8bit_fans_cfg` | `\_SB.PCI0.LPC0.EC0.FANS` |
| Lenovo | Lenovo V14 G2 ITL | `82KA` | 2 | `yoga_pro_83dn_cfg` | `\_SB.PC00.LPCB.EC0.FANS` / `\_SB.PC00.LPCB.EC0.FA2S` |
| LOQ | LOQ 15IRH8 | `82XV/83EU` | 2 | `loq_15iax9_8bit_dual_cfg` | `\_SB.PC00.LPCB.EC0.FA1S` / `\_SB.PC00.LPCB.EC0.FA2S` |

---

## Wave 2 — Shared `PCI0.LPCB.EC0.FANS + FA2S` Config (12 Verified Models, 1 New Shared Struct)
All models in this wave share the exact same **8-bit ×100 dual-fan** EC layout (`\_SB.PCI0.LPCB.EC0.FANS` + `\_SB.PCI0.LPCB.EC0.FA2S`), requiring only **one** new shared `yogafan_config` struct.

| Family | Model | Machine Type | Year | Fans | Scale |
| :--- | :--- | :---: | :---: | :---: | :---: |
| Ideapad | IdeaPad 3 17IIL05 | `81WF` | 2020 | 2 | 8-bit ×100 |
| Ideapad | Ideapad 320-15ISK | `80XH` | 2017 | 2 | 8-bit ×100 |
| Ideapad | Ideapad 330-15IGM | `81D1` | 2020 | 2 | 8-bit ×100 |
| Ideapad | Ideapad 330-15IKB | `81DE` | 2020 | 2 | 8-bit ×100 |
| Ideapad | IdeaPad Gaming 3 15IMH05 | `81Y4` | 2023 | 2 | 8-bit ×100 |
| Ideapad | Ideapad L340-15IRH Gaming | `81LK` | 2021 | 2 | 8-bit ×100 |
| Ideapad | Ideapad S145-15IWL | `81MV/81S9` | 2019 | 2 | 8-bit ×100 |
| Ideapad | IdeaPad 310-15IKB | `80TV` | 2016 | 2 | 8-bit ×100 |
| Legion | Legion 5 15IMH6 | `82NL` | 2022 | 2 | 8-bit ×100 |
| Legion | Legion Y540-15IRH-PG0 | `81SY` | 2020 | 2 | 8-bit ×100 |
| Legion | Legion Y7000 2019 PG0 | `81T0` | 2019 | 2 | 8-bit ×100 |
| Legion | Legion Y7000 (2018) | `81FW` | 2018 | 2 | 8-bit ×100 |

---

## Wave 3 — Specialized / Legacy EC Layouts (6 Verified Models)
Verified models with less common EC namespaces (`PCI0.LPC0.EC0.ERPM`, `PCI0.LPC0.H_EC`, single-fan `PCI0.LPCB.EC0.FANS`, etc.), grouped into dedicated follow-up patches.

| Family | Model | Machine Type | Fans | Scale | ACPI Path(s) |
| :--- | :--- | :---: | :---: | :---: | :--- |
| Ideapad | Ideapad 710S-13ISK | `80SW/80VQ/80W3` | 2 | 8-bit ×100 | `\_SB.PCI0.LPCB.EC0.FANS` / `\_SB.PCI0.LPCB.EC0.ERPM` |
| Ideapad | IdeaPad Flex 5 14ITL05 | `82HS` | 1 | 8-bit ×100 | `\_SB.PC00.LPCB.EC0.FANS` |
| Legion | Legion S7 15ACH6 | `82K8` | 2 | 8-bit ×100 | `\_SB.PCI0.LPC0.H_EC.FANS` / `\_SB.PCI0.LPC0.H_EC.FA2S` |
| Yoga | Yoga 6 13ALC6 | `82ND` | 1 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.ERPM` |
| Lenovo | Lenovo G50-80 | `80E5` | 1 | 8-bit ×100 | `\_SB.PCI0.LPCB.EC0.FANS` |
| Lenovo | Lenovo G50-45 | `80E3` | 1 | 8-bit ×100 | `\_SB.PCI0.LPC0.EC0.ERPM` |

---

## Future Research (Pending Real-Hardware `Tested-by:`)
### 1. Discrete-Step EC Tachometers (`N_max > 0`)
Models whose EC reports discrete steps rather than continuous `×100` or direct `×1` RPM require a linear-span formula (`raw * r_max / n_max`). Per `linux-hwmon` upstream standards, this logic will only be submitted once verified on real hardware with a community `Tested-by:`.

- **Ideapad 510S-14ISK (`80TK/80UV`)** — `N_max = 35`, `R_max = 3690`, `Multiplier = 90`, Path: `\_SB.PCI0.LPC0.EC0.FANS`

### 2. Per-Model RLLag Physics Tuning (`r_max`, `tau_ms`, `slew_time_s`, `stop_threshold`)
The mainline driver currently uses a single clean global RLLag filter profile (`tau = 1000 ms`, `slew = 1500 RPM/s`, `stop_threshold = 50 RPM`) that works reliably across all live-tested laptops. Per-chassis physics parameters are tracked in [`yogafan_v3_quirks_database.ods`](Prototype/PSREF/yogafan_v3_quirks_database.ods) and will only be proposed upstream in a dedicated patch if real-world hardware measurements demonstrate a concrete need.

---

## How to Contribute (`Tested-by:` or New DSDT)
1. **Your laptop is in Wave 1–3 above?** Build and test `yogafan.ko` locally and open an issue with your `dmidecode` strings + `sensors` output to earn a `Tested-by:` credit in the mainline commit and `Documentation/hwmon/yogafan.rst`.
2. **Your laptop is not listed yet?** Extract your DSDT following [`Prototype/DSDT/README.md`](Prototype/DSDT/README.md) and open a `[DSDT Entry]` GitHub Issue.
