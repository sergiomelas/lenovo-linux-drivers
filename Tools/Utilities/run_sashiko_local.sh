#!/bin/bash
# run_sashiko_local.sh

##################################################################
#                                                                #
#      Local Static Analysis & Sashiko AI Review Runner          #
#             Developed by Sergio Melas 2026                     #
#                                                                #
#                  Email: sergiomelas@gmail.com                  #
#                      Released under GPL V2.0                   #
#                                                                #
##################################################################
# Usage:
#   ./Tools/Utilities/run_sashiko_local.sh                        # Full multi-stage 4-gate check + Sashiko AI review
#   ./Tools/Utilities/run_sashiko_local.sh --no-ai                # Static checks + patch extraction only
#   ./Tools/Utilities/run_sashiko_local.sh -m gemini-4-helium     # Override Gemini model (requires Cloud Billing for >20 req/day)
#   ./Tools/Utilities/run_sashiko_local.sh --cheap                # Fast single-stage Sashiko review (less thorough)
#   ./Tools/Utilities/run_sashiko_local.sh --effort high          # Reasoning effort (low|mid|high|dynamic; default: dynamic)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
KERNEL_DIR="${KERNEL_DIR:-$REPO_ROOT/linux-guenter-last/linux-guenter-last}"
PATCH_DIR="${PATCH_DIR:-$REPO_ROOT/Lenovo_Drivers/Commits/Yogafan/Next_in_Kernel/diff}"
KEY_FILE="${SASHIKO_KEY_FILE:-$REPO_ROOT/Tools/SasHiko/Key/Api Key Local SASHIKO.thx}"
SMATCH_KCHECKER="${SMATCH_KCHECKER:-$REPO_ROOT/Tools/smatch/smatch_scripts/kchecker}"
BASE_REF="${BASE_REF:-hwmon/hwmon-next}"
DRIVER_OBJ="drivers/hwmon/yogafan.o"
DRIVER_SRC="drivers/hwmon/yogafan.c"

NO_AI=false
CHEAP_FLAG=""
EFFORT_LEVEL="dynamic"
MODEL_OVERRIDE=""

while [ $# -gt 0 ]; do
    case "$1" in
        --no-ai)
            NO_AI=true
            shift
            ;;
        --cheap)
            CHEAP_FLAG="--cheap"
            shift
            ;;
        --full-ai)
            CHEAP_FLAG=""
            shift
            ;;
        --effort)
            EFFORT_LEVEL="${2:-dynamic}"
            shift 2
            ;;
        -m|--model)
            MODEL_OVERRIDE="${2:-}"
            shift 2
            ;;
        -h|--help)
            sed -n '13,18p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown option: $1 (use --help)" >&2
            exit 1
            ;;
    esac
done

# Ensure ~/.cargo/bin is searchable for sashiko
export PATH="$HOME/.cargo/bin:$PATH"
SASHIKO_BIN="$(command -v sashiko || true)"

# Validate target kernel tree & patches
if [ ! -d "$KERNEL_DIR/.git" ]; then
    echo "Error: Kernel git tree not found at $KERNEL_DIR" >&2
    exit 1
fi

mapfile -t PATCH_FILES < <(find "$PATCH_DIR" -maxdepth 1 -type f -name "000[1-9]-*.patch" | sort)
if [ "${#PATCH_FILES[@]}" -eq 0 ]; then
    echo "Error: No 000[1-9]-*.patch files found in $PATCH_DIR" >&2
    exit 1
fi

# Silently load API key if needed and not already exported
if [ "$NO_AI" = false ] && [ -z "${LLM_API_KEY:-}" ] && [ -z "${GEMINI_API_KEY:-}" ]; then
    if [ -f "$KEY_FILE" ]; then
        _key="$(grep -v '^\s*#' "$KEY_FILE" | grep -v '^\s*$' | head -n 1 | tr -d ' \t\r\n' | sed 's/^.*=//; s/^"//; s/"$//')"
        if [ -n "$_key" ]; then
            export LLM_API_KEY="$_key"
            export GEMINI_API_KEY="$_key"
            unset _key
        fi
    fi
fi

# Save original kernel branch and ALWAYS restore clean state on exit
ORIG_BRANCH="$(git -C "$KERNEL_DIR" rev-parse --abbrev-ref HEAD)"
TMP_BRANCH="sashiko-review-tmp-$$"

cleanup() {
    if [ -d "$KERNEL_DIR/.git" ]; then
        git -C "$KERNEL_DIR" am --abort >/dev/null 2>&1 || true
        git -C "$KERNEL_DIR" checkout -q "$ORIG_BRANCH" >/dev/null 2>&1 || true
        git -C "$KERNEL_DIR" branch -D "$TMP_BRANCH" >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT

cd "$KERNEL_DIR"

echo "=== [0/4] PREPARING TEMPORARY GIT BRANCH ($BASE_REF) ==="
git checkout -q -b "$TMP_BRANCH" "$BASE_REF"
for pfile in "${PATCH_FILES[@]}"; do
    echo "  Applying: $(basename "$pfile")"
    git am -q "$pfile"
done
echo "  Applied ${#PATCH_FILES[@]} patch(es) cleanly onto $BASE_REF."

echo -e "\n=== [1/4] CHECKPATCH (--strict --codespell) ==="
./scripts/checkpatch.pl --strict --codespell "${PATCH_FILES[@]}" || true

echo -e "\n=== [2/4] SPARSE + W=1 ($DRIVER_OBJ) ==="
if [ -f ".config" ] && command -v sparse >/dev/null 2>&1; then
    rm -f "$DRIVER_OBJ"
    if grep -q "^CONFIG_CC_IS_CLANG=y" .config 2>/dev/null; then
        make -j"$(nproc)" LLVM=1 C=1 CF="-Wbitwise -Wnon-pointer-null" W=1 "$DRIVER_OBJ"
    else
        make -j"$(nproc)" C=1 CF="-Wbitwise -Wnon-pointer-null" W=1 "$DRIVER_OBJ"
    fi
else
    echo "  Skipped (requires .config in $KERNEL_DIR and 'sparse' installed)."
fi

echo -e "\n=== [3/4] SMATCH (Optional Logic/Overflow Check) ==="
if [ -f ".config" ] && [ -x "$SMATCH_KCHECKER" ]; then
    if grep -q "^CONFIG_CC_IS_CLANG=y" .config 2>/dev/null; then
        LLVM=1 "$SMATCH_KCHECKER" "$DRIVER_SRC"
    else
        "$SMATCH_KCHECKER" "$DRIVER_SRC"
    fi
else
    echo "  Skipped (requires .config in $KERNEL_DIR and smatch at $SMATCH_KCHECKER)."
fi

echo -e "\n=== [4/4] SASHIKO AI REVIEW ==="
if [ -z "$SASHIKO_BIN" ]; then
    echo "Error: 'sashiko' binary not found. Install with: cargo install sashiko" >&2
    exit 1
fi

SASHIKO_ARGS=(review --project linux --effort "$EFFORT_LEVEL")
[ -n "$CHEAP_FLAG" ] && SASHIKO_ARGS+=("$CHEAP_FLAG")
[ -n "$MODEL_OVERRIDE" ] && SASHIKO_ARGS+=(-m "$MODEL_OVERRIDE")

if [ "$NO_AI" = true ]; then
    SASHIKO_ARGS+=(--no-ai)
elif [ -z "${LLM_API_KEY:-}" ]; then
    echo "Error: No API key found in LLM_API_KEY or $KEY_FILE" >&2
    exit 1
fi

"$SASHIKO_BIN" "${SASHIKO_ARGS[@]}" "${BASE_REF}..HEAD"
