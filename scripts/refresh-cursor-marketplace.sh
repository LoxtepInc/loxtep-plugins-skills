#!/usr/bin/env bash
# Point Cursor's loxtep user marketplace at the latest commit on main.
#
# Why this exists: Cursor's `plugin marketplace update loxtep` reports success
# but leaves gitRef on the commit that was indexed when the marketplace was
# added. Remove + add is what moves it.
#
# Cursor only. Grok Build installs its own `agent` and `cursor-agent` commands,
# so this script looks for a CLI that is really Cursor's. See README.md for Grok.
#
# Usage (on a machine with the Cursor CLI logged in):
#   ./scripts/refresh-cursor-marketplace.sh
#   EXPECTED_VERSION=<semver> ./scripts/refresh-cursor-marketplace.sh
#   CURSOR_CLI=/path/to/cursor-agent ./scripts/refresh-cursor-marketplace.sh
set -euo pipefail

REPO_URL="${REPO_URL:-https://github.com/LoxtepInc/loxtep-plugins-skills}"
MARKETPLACE_NAME="${MARKETPLACE_NAME:-loxtep}"
EXPECTED_VERSION="${EXPECTED_VERSION:-}"

for tool in node git; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "error: ${tool} not on PATH" >&2
    exit 1
  fi
done

# Cursor prints a bare date version (2026.12.02-8b70b6c); Grok prints "grok …".
is_cursor_cli() {
  local version
  version="$("$1" --version 2>/dev/null </dev/null | head -1)" || return 1
  [[ "${version}" =~ ^[0-9]{4}\.[0-9]{2}\.[0-9]{2}- ]]
}

find_cursor_cli() {
  local candidate
  if [[ -n "${CURSOR_CLI:-}" ]]; then
    is_cursor_cli "${CURSOR_CLI}" && printf '%s\n' "${CURSOR_CLI}"
    return
  fi
  while IFS= read -r candidate; do
    if [[ -n "${candidate}" ]] && is_cursor_cli "${candidate}"; then
      printf '%s\n' "${candidate}"
      return 0
    fi
  done < <(
    command -v cursor-agent || true
    command -v agent || true
    find "${HOME}/.local/share/cursor-agent/versions" \
      -mindepth 2 -maxdepth 2 -name cursor-agent 2>/dev/null | sort -r
  )
  return 1
}

# Prints the commit Cursor has indexed for this marketplace, or nothing.
indexed_ref() {
  "${CLI}" plugin marketplace list --format json </dev/null | node -e '
    let s = "";
    process.stdin.on("data", (d) => (s += d)).on("end", () => {
      const parsed = JSON.parse(s);
      const list = Array.isArray(parsed) ? parsed : parsed.marketplaces ?? [];
      const match = list.find((m) => m.name === process.argv[1]);
      console.log(match?.gitRef ?? "");
    });
  ' "${MARKETPLACE_NAME}"
}

if ! CLI="$(find_cursor_cli)"; then
  echo "error: Cursor CLI not found. 'agent' and 'cursor-agent' may belong to Grok on this machine." >&2
  echo "Install it from https://cursor.com/cli, or set CURSOR_CLI to its path." >&2
  exit 1
fi
echo "Cursor CLI: ${CLI}"

LATEST="$(git ls-remote "${REPO_URL}" refs/heads/main | cut -f1)"
if [[ ! "${LATEST}" =~ ^[0-9a-f]{40}$ ]]; then
  echo "error: could not read the latest commit of ${REPO_URL}" >&2
  exit 1
fi

# Reads Cursor's state before changing it, so a login problem stops here.
BEFORE="$(indexed_ref)"
echo "Before: ${BEFORE:-not added}"

if [[ "${BEFORE}" != "${LATEST}" ]]; then
  if [[ -n "${BEFORE}" ]]; then
    "${CLI}" plugin marketplace remove "${MARKETPLACE_NAME}" </dev/null
  fi
  if ! "${CLI}" plugin marketplace add "${REPO_URL}" </dev/null; then
    echo "error: the marketplace is not added right now. Add it back with:" >&2
    echo "  ${CLI} plugin marketplace add ${REPO_URL}" >&2
    exit 1
  fi
fi

AFTER="$(indexed_ref)"
if [[ "${AFTER}" != "${LATEST}" ]]; then
  echo "error: Cursor points at '${AFTER:-nothing}', expected ${LATEST}" >&2
  exit 1
fi

RAW_URL="${REPO_URL/github.com/raw.githubusercontent.com}/${AFTER}/cursor/.cursor-plugin/plugin.json"
VERSION="$(node -e '
  fetch(process.argv[1])
    .then((r) => (r.ok ? r.json() : Promise.reject(new Error(`HTTP ${r.status}`))))
    .then((p) => console.log(p.version))
    .catch((e) => { console.error(`error: ${e.message}`); process.exit(1); });
' "${RAW_URL}")"
echo "After:  ${AFTER} (${VERSION})"

if [[ -n "${EXPECTED_VERSION}" && "${VERSION}" != "${EXPECTED_VERSION}" ]]; then
  echo "error: expected version ${EXPECTED_VERSION}, got ${VERSION}" >&2
  exit 1
fi

echo "OK. Restart Cursor to load it."
