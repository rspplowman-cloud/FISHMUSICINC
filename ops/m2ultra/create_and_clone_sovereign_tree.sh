#!/usr/bin/env bash
# ============================================================================
# M2ULTRA Sovereign Directory Builder + Forgejo/GitHub Clone Script  (v2)
# Authority: RSP001 | Origin: M2ULTRA | Policy: Rule Zero + Vault/Mount Safe
#
# v2 fixes over v1:
#   - Clones BEFORE scaffolding (v1 pre-created subdirs, so `git clone` failed
#     with "destination path already exists and is not an empty directory").
#   - Creates the destination before a local `git init` (v1 aborted on
#     THE-GATHERING because its directory never existed).
#   - Never prompts for credentials (GIT_TERMINAL_PROMPT=0) and never hangs on
#     a dead remote (low-speed abort).
#   - Path guard resolves symlinks, and covers VAULT_ROOT too.
#   - Refuses to touch a non-empty, non-git directory instead of clobbering it.
#   - Receipt status reflects what actually happened (VERIFIED / PARTIAL),
#     instead of a hardcoded "VERIFIED". Exit code is non-zero on PARTIAL.
#   - Locally initialised repos get `origin` pointed at Forgejo, so the first
#     push lands in the canonical place once the remote exists.
# ============================================================================
set -euo pipefail
umask 022

BASE_ROOT="${NOIZY_BASE_ROOT:-/Users/m2ultra/NOIZY}"
VAULT_ROOT="${NOIZY_VAULT_ROOT:-/Users/m2ultra/NOIZYVAULT}"
RECEIPT_DIR="${VAULT_ROOT}/receipts"
FORGEJO_BASE="${FORGEJO_BASE_URL:-http://127.0.0.1:3300/RSPNOIZY}"
# Space-separated GitHub owners, tried in order.
GITHUB_BASES="${GITHUB_BASE_URLS:-https://github.com/RSPNOIZY https://github.com/rspplowman-cloud}"

export GIT_TERMINAL_PROMPT=0
GIT_NET=(git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15)

# ---- Guard: resolve real paths, refuse protected / low-space volumes --------
resolve_path() {
  # Resolve the deepest existing ancestor (follows symlinks), re-append the rest.
  python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1"
}
for guarded in "$BASE_ROOT" "$VAULT_ROOT" "$RECEIPT_DIR"; do
  real="$(resolve_path "$guarded")"
  for p in "$guarded" "$real"; do
    case "$p" in
      /Volumes/AQUARIUM* | *NOIZY_POOL_B*)
        echo "[ERROR] Refusing write to protected/low-space path: $guarded -> $real" >&2
        exit 1 ;;
    esac
  done
done

# ---- Repo registry: name | scaffold subdirs (created AFTER clone/init) ------
REPOS=(
  "noisyfish-monorepo|migrations src/router src/proof src/ui workflows scripts"
  "dreamchamber-brass-console|ui audio consent infra"
  "harmonic-compiler|daemon/src sc_synth n8n infra"
  "founding-booth|capture seal ledger infra"
  "THE-GATHERING|"
)

echo "[1/5] Creating root and vault directories..."
mkdir -p \
  "${BASE_ROOT}/bin" \
  "${BASE_ROOT}/repos" \
  "${VAULT_ROOT}/01_MASTERS_IMMUTABLE" \
  "${VAULT_ROOT}/voice_sources/talespin" \
  "${VAULT_ROOT}/voice_sources/clac" \
  "${RECEIPT_DIR}"

OUTCOMES="$(mktemp)"
trap 'rm -f "$OUTCOMES"' EXIT
FAILURES=0
record() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$OUTCOMES"; }

remote_exists() { "${GIT_NET[@]}" ls-remote --heads "$1" >/dev/null 2>&1; }

clone_or_sync() {
  local name="$1" dest="$2"

  if [[ -d "${dest}/.git" ]]; then
    echo "[sync]  ${name}"
    if ! "${GIT_NET[@]}" -C "$dest" remote | grep -q .; then
      record "$name" "local_only" "no remote configured"; return 0
    fi
    local origin_url; origin_url="$(git -C "$dest" remote get-url origin 2>/dev/null || true)"
    if [[ -n "$origin_url" ]] && ! remote_exists "$origin_url" \
       && [[ -z "$(git -C "$dest" for-each-ref refs/remotes)" ]]; then
      # Initialised locally, remote not created yet: waiting, not broken.
      record "$name" "awaiting_remote" "create ${origin_url} then push"; return 0
    fi
    if "${GIT_NET[@]}" -C "$dest" fetch --all --prune --quiet \
       && { ! git -C "$dest" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1 \
            || "${GIT_NET[@]}" -C "$dest" pull --ff-only --quiet; }; then
      record "$name" "synced" "$(git -C "$dest" remote get-url origin 2>/dev/null || echo -)"
    else
      echo "[WARN]  ${name}: fetch or fast-forward failed (diverged or unreachable)" >&2
      record "$name" "sync_failed" "fetch/ff-only failed"; FAILURES=$((FAILURES+1))
    fi
    return 0
  fi

  if [[ -e "$dest" ]] && [[ -n "$(ls -A "$dest" 2>/dev/null)" ]]; then
    echo "[ERROR] ${dest} exists, is non-empty and is not a git repo; leaving it untouched" >&2
    record "$name" "refused" "non-empty non-git directory"; FAILURES=$((FAILURES+1))
    return 0
  fi
  rmdir "$dest" 2>/dev/null || true   # empty dir is fine to replace

  local url
  for url in "${FORGEJO_BASE}/${name}.git" $(for b in $GITHUB_BASES; do echo "${b}/${name}.git"; done); do
    if remote_exists "$url"; then
      echo "[clone] ${name} <- ${url}"
      if "${GIT_NET[@]}" clone --quiet "$url" "$dest"; then
        record "$name" "cloned" "$url"; return 0
      fi
      echo "[WARN]  clone from ${url} failed, trying next source" >&2
      rm -rf "$dest"
    fi
  done

  echo "[init]  ${name}: no reachable remote; initialising local repo"
  mkdir -p "$dest"
  git -C "$dest" init --quiet -b main
  git -C "$dest" remote add origin "${FORGEJO_BASE}/${name}.git"
  record "$name" "initialized_local" "origin preset to ${FORGEJO_BASE}/${name}.git (not yet pushed)"
}

echo "[2/5] Cloning / syncing repositories..."
for entry in "${REPOS[@]}"; do
  clone_or_sync "${entry%%|*}" "${BASE_ROOT}/repos/${entry%%|*}"
done

echo "[3/5] Scaffolding repo subdirectories (only where missing)..."
for entry in "${REPOS[@]}"; do
  name="${entry%%|*}"; dirs="${entry#*|}"
  dest="${BASE_ROOT}/repos/${name}"
  [[ -d "${dest}/.git" ]] || continue          # skip refused repos
  for d in $dirs; do
    if [[ ! -d "${dest}/${d}" ]]; then
      mkdir -p "${dest}/${d}"
      touch "${dest}/${d}/.gitkeep"            # empty dirs are invisible to git
    fi
  done
done

echo "[4/5] Writing directory & clone manifest..."
MANIFEST_PATH="${BASE_ROOT}/repos/DIRECTORY_CLONE_MANIFEST.json"
STATUS="VERIFIED"; [[ $FAILURES -eq 0 ]] || STATUS="PARTIAL"
python3 - "$BASE_ROOT" "$MANIFEST_PATH" "$OUTCOMES" "$STATUS" <<'PY'
import hashlib, json, subprocess, sys
from datetime import datetime, timezone
from pathlib import Path

base, manifest_out, outcomes_path, status = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4]

def git(path, *args):
    r = subprocess.run(["git", "-C", str(path), *args], capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else None

outcomes = {}
for line in Path(outcomes_path).read_text().splitlines():
    name, result, detail = line.split("\t", 2)
    outcomes[name] = {"result": result, "detail": detail}

entries = []
for name, oc in outcomes.items():
    p = base / "repos" / name
    is_git = (p / ".git").exists()
    entries.append({
        "repo": name,
        "path": str(p),
        "result": oc["result"],
        "detail": oc["detail"],
        "head": git(p, "rev-parse", "HEAD") if is_git else None,
        "branch": git(p, "rev-parse", "--abbrev-ref", "HEAD") if is_git else None,
        "origin": git(p, "remote", "get-url", "origin") if is_git else None,
        "dirty": bool(git(p, "status", "--porcelain")) if is_git else None,
    })

doc = {
    "standard": "THE_PLOWMAN_STANDARD_v1.0",
    "authority": "RSP001",
    "origin_host": "M2ULTRA",
    "timestamp_utc": datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ"),
    "base_root": str(base),
    "status": status,
    "repositories": entries,
}
# content_sha256 = SHA-256 of this document's canonical JSON *without* this field
# (sort_keys, default separators). Recompute by removing the key and re-hashing.
doc["content_sha256"] = hashlib.sha256(json.dumps(doc, sort_keys=True).encode()).hexdigest()
manifest_out.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")
for e in entries:
    print(f"  {e['result']:<18} {e['repo']:<28} {e['head'] or '-'}")
PY

echo "[5/5] Emitting Rule Zero receipt..."
sha256_file() { if command -v shasum >/dev/null; then shasum -a 256 "$1"; else sha256sum "$1"; fi | awk '{print $1}'; }
TS="$(date -u +%Y%m%dT%H%M%SZ)"
RCPT_FILE="${RECEIPT_DIR}/dir_and_clone_${TS}.json"
SHA_VAL="$(sha256_file "$MANIFEST_PATH")"
cat > "$RCPT_FILE" <<EOF
{
  "receipt_id": "rcpt_dir_clone_${TS}",
  "action": "CREATE_DIRS_AND_CLONE_REPOS",
  "origin_node": "M2ULTRA",
  "actor": "RSP001",
  "status": "${STATUS}",
  "failures": ${FAILURES},
  "manifest_path": "${MANIFEST_PATH}",
  "manifest_file_sha256": "${SHA_VAL}",
  "created_at": "${TS}"
}
EOF
chmod 444 "$RCPT_FILE"   # receipts are append-only by convention
echo "[ok] Receipt (${STATUS}) saved to ${RCPT_FILE}"
[[ "$STATUS" == "VERIFIED" ]]
