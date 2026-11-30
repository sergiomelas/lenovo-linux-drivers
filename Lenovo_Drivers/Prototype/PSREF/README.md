# Lenovo PSREF Master Quirk Database (`yogafan_v3_quirks_database.ods`)

> **Author & Maintainer:** Sergio Melas (`sergiomelas@gmail.com`) | **Source:** https://psref.lenovo.com/ | **Upstream Roadmap:** [`../../ROADMAP.md`](../../ROADMAP.md)

---

## Overview

[`yogafan_v3_quirks_database.ods`](yogafan_v3_quirks_database.ods) is the master x86 Lenovo laptop reference database (**945 pure x86 models** across `Head` + live `Dashboard` + 8 product tabs + `Notes`), mapping official Lenovo PSREF Machine Types (`DMI_PRODUCT_NAME`) to verified ACPI EC tachometer paths, bit-widths, multipliers, physics parameters, and DSDT qualification status.

> [!NOTE]
> **Strict Evidence Policy (`Col E`):** `Driver Target` is set to `Yogafan`, `WMI`, or `N/A` **only** when verified from an audited DSDT/SSDT dump (or `thinkpad_acpi` for ThinkPad). All unverified consumer models without a DSDT are marked `To define`.

## Covered Lenovo Product Families

| Tab | Role / Status |
|---|---|
| `Dashboard` | Live LibreOffice Calc summary (`Total x86`, `Added`, `To add`, `Not Compatible`, `To explore`, `% Classified`, driver targets) |
| `Thinkpad` | 260 models — managed by mainline `thinkpad_acpi` (`Not Compatible` with `yogafan`) |
| `Thinkbook` | 67 models — active DSDT audit |
| `Ideapad` | 301 models — active DSDT audit |
| `Legion` | 83 models — active DSDT audit |
| `Yoga` | 112 models — active DSDT audit |
| `Lenovo` | 108 models — active DSDT audit |
| `LOQ` | 5 models — active DSDT audit |
| `ZhaoYang` | 9 models — active DSDT audit |
| `Notes` | Physics scaling formulas (`Yoga 7 14ACN6` 85 mm reference), Col `W` (`DSDT Status`) definitions & Col `E` Strict Evidence Policy |

## Schema Highlights (Columns `A..W`)

- **`A..D`:** Index `#`, Marketing Name, Machine Type (`DMI_PRODUCT_NAME`), 1st Announce Year.
- **`E..H`:** Driver Target (`Yogafan`, `WMI`, `thinkpad_acpi`, `N/A (Fanless / No EC tach)`, `To define`), Bit-Width (`8`/`16`), Multiplier (`100`/`1`), `N_max`.
- **`I..L`:** Physics parameters (`R_max`, `Tau_ms`, integer `Slew_time_s`, `Stop_Threshold = 50`).
- **`M..Q`:** Plain ACPI paths (`ACPI Path 1..5`).
- **`R..W`:** Physics Class, Source of Physics, **Source of Paths (`T`, clickable URLs)**, **Verified PSREF Link (`U`, clickable URLs)**, AI Review (`V`), **DSDT Status (`W`: `Added`, `To add`, `To explore`, `Not Compatible`)**.

## Updating from PSREF

1. Visit https://psref.lenovo.com/ (current products) or https://psref.lenovo.com/l/Withdrawn/ (legacy products).
2. Open the target family -> **Models** tab.
3. Match the **Model Name** column header and the **Machine Type** (`DMI_PRODUCT_NAME`) identifier.
