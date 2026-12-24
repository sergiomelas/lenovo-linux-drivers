# Sashiko Local: Official Installation & Usage Guide (2026)

> **Author:** Sergio Melas (`sergiomelas@gmail.com`) | **Project:** https://sashiko.dev (`sashiko v0.9.5+`)

---

## 1. Prerequisites (Debian / Ubuntu)

Install Git, Rust/Cargo (`1.90+`), and Sparse:

```bash
sudo apt update
sudo apt install -y git cargo rustc sparse
rustc --version && cargo --version && which sparse
```

## 2. Install Official Sashiko CLI

```bash
cargo install sashiko
echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc
sashiko --version
```

## 3. Initialize Configuration & Kernel Prompts

```bash
sashiko init
```

This writes `~/.config/sashiko.toml` and installs the official kernel prompts in `~/.local/share/sashiko/prompts/`.

Example `~/.config/sashiko.toml`:
```toml
[ai]
provider = "gemini"
model = "gemini-3.5-flash-lite"

[review]
concurrency = 1
```

> [!NOTE]
> On Free Tier Google AI Studio keys, standard/helium models (`gemini-4-helium`, `gemini-3.5-flash`, etc.) are capped at 20 requests/day (`GenerateRequestsPerDayPerProjectPerModel-FreeTier`), which is too low for a full multi-stage review. Use `gemini-3.5-flash-lite` with `concurrency = 1` for free full multi-stage reviews, or attach a Google Cloud Billing account in Google AI Studio for `gemini-4-helium` / `gemini-4-carbon` / `pro` models.

## 4. API Key Configuration (Never Commit Keys to Git)

Obtain a key at https://aistudio.google.com/api-keys.

- **Current session:**
  ```bash
  export LLM_API_KEY="YOUR_GEMINI_API_KEY"
  export GEMINI_API_KEY="$LLM_API_KEY"
  ```
- **Load silently from local key file (ignored by `.gitignore`):**
  ```bash
  export LLM_API_KEY="$(grep -v '^\s*#' "Tools/SasHiko/Key/Api Key Local SASHIKO.thx" | grep -v '^\s*$' | head -n 1 | tr -d ' \t\r\n' | sed 's/^.*=//; s/^"//; s/"$//')"
  export GEMINI_API_KEY="$LLM_API_KEY"
  ```

## 5. One-Command Automated Runner (Recommended)

From the repository root (with `linux-guenter-last/linux-guenter-last` extracted and clean on `hwmon/hwmon-next`), run:

```bash
# Full multi-stage 4-gate check: git am + checkpatch + sparse W=1 + optional smatch + Sashiko AI review (--effort dynamic, NO --cheap)
./Tools/Utilities/run_sashiko_local.sh

# Static checks + patch extraction only (no API calls)
./Tools/Utilities/run_sashiko_local.sh --no-ai

# Override Gemini model (if Google Cloud Billing is enabled)
./Tools/Utilities/run_sashiko_local.sh -m gemini-4-helium

# Maximum reasoning effort across all review stages
./Tools/Utilities/run_sashiko_local.sh --effort high

# Fast single-stage review (less thorough, skips deep multi-stage cross-checks)
./Tools/Utilities/run_sashiko_local.sh --cheap
```

What the runner does automatically:
1. Silently loads `LLM_API_KEY` / `GEMINI_API_KEY` from `Tools/SasHiko/Key/Api Key Local SASHIKO.thx` (never prints the key).
2. Creates a temporary git branch on `hwmon/hwmon-next` and applies `Lenovo_Drivers/Commits/Yogafan/Next_in_Kernel/diff/000[1-9]-*.patch` via `git am`.
3. Runs `checkpatch.pl --strict --codespell`, `sparse` (`C=1 W=1`, if `.config` exists), optional `smatch`, and full multi-stage `sashiko review --project linux --effort dynamic hwmon/hwmon-next..HEAD` (no `--cheap`).
4. Always restores `linux-guenter-last` back to its original clean branch via an `EXIT` trap (even on `Ctrl+C` or error).

## 6. Manual Step-by-Step Static Checks + Sashiko Review

Run from inside your patched kernel tree (anchored on `hwmon-next`):

```bash
# 1. Checkpatch (skip 0000-cover-letter.patch)
./scripts/checkpatch.pl --strict --codespell ../000[1-9]-hwmon-yogafan-*.patch

# 2. Sparse + strict compiler warnings (W=1)
rm -f drivers/hwmon/yogafan.o
make C=1 CF="-Wbitwise -Wnon-pointer-null" W=1 drivers/hwmon/yogafan.o

# 3. Fast hwmon Sphinx doc check
make SPHINXDIRS=hwmon htmldocs

# 4. Full multi-stage Sashiko AI review on your commit range (no --cheap)
sashiko review --project linux -m gemini-3.5-flash-lite --effort dynamic HEAD~2..HEAD
```

Useful flags: `--cheap` (fewer API turns), `--no-ai` (patch extraction check only), `--resume` (continue interrupted review), `--design` (series-level design check).

## 7. Optional: Smatch Installation (Control-Flow & Overflow Engine)

`run_sashiko_local.sh` automatically invokes `smatch` at Gate `[3/4]` if installed under `Tools/smatch/`:

```bash
sudo apt install -y coccinelle build-essential libssl-dev libelf-dev sqlite3 libsqlite3-dev
cd Tools/
git clone git://repo.or.cz/smatch.git
cd smatch && make
```

Manual single-file check from inside the kernel tree:
```bash
../../Tools/smatch/smatch_scripts/kchecker drivers/hwmon/yogafan.c
```

## 8. Interpreting Static Analysis Results

- **Checkpatch:** Aim for `total: 0 errors, 0 warnings, 0 checks` (on shallow clones, an `Unknown commit id` warning on a `Fixes:` tag is expected when the referenced commit predates the shallow depth).
- **Sparse:** Watch for `warning: cast to restricted...` (missing `__le16` / `__u32` endian annotations) or `__iomem` address-space mismatches.
- **Smatch:** Watch for `error: buffer overflow`, uninitialized variables, or `potential null dereference`.
