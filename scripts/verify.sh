#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

GODOT_BIN=""
if command -v godot >/dev/null 2>&1; then
  GODOT_BIN="$(command -v godot)"
elif [ -x "${HOME}/.local/bin/godot" ]; then
  GODOT_BIN="${HOME}/.local/bin/godot"
else
  echo "FAIL: godot not found in PATH or \$HOME/.local/bin/godot"
  exit 1
fi

PROJECT_FILE="$(find "${REPO_ROOT}" -maxdepth 3 -name 'project.godot' -not -path '*/.git/*' -not -path '*/.godot/*' -print -quit || true)"
if [ -z "${PROJECT_FILE}" ]; then
  echo "FAIL: project.godot not found"
  exit 1
fi
PROJECT_DIR="$(dirname "${PROJECT_FILE}")"

ERR_PATTERN='ERROR|SCRIPT ERROR|Parse Error|FAIL'
MODE="changed"

case "${1:-}" in
  --import)
    MODE="import"
    ;;
  --all)
    MODE="all"
    ;;
  "")
    MODE="changed"
    ;;
  *)
    echo "FAIL: unknown flag '${1}' (expected --import, --all, or none)"
    exit 1
    ;;
esac

refresh_repo_map() {
  if [ -f "${SCRIPT_DIR}/generate_repo_map.py" ] && command -v python3 >/dev/null 2>&1; then
    python3 "${SCRIPT_DIR}/generate_repo_map.py" >/dev/null 2>&1 || true
  fi
}

if [ "${MODE}" = "import" ]; then
  set +e
  OUT="$("${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --import --quit 2>&1)"
  RC=$?
  set -e
  MATCHED="$(printf '%s\n' "${OUT}" | grep -E "${ERR_PATTERN}" || true)"
  if [ -n "${MATCHED}" ]; then
    printf '%s\n' "${MATCHED}"
    exit 1
  fi
  if [ "${RC}" -ne 0 ]; then
    echo "FAIL: godot --import exited with status ${RC}"
    exit 1
  fi
  refresh_repo_map
  echo "VERIFY OK (import)"
  exit 0
fi

declare -a SCRIPTS=()
if [ "${MODE}" = "all" ]; then
  while IFS= read -r -d '' f; do
    SCRIPTS+=("${f}")
  done < <(find "${PROJECT_DIR}" -type f -name '*.gd' \
    -not -path '*/.git/*' \
    -not -path '*/.godot/*' \
    -not -path '*/addons/*' \
    -not -path '*/build/*' \
    -print0 | sort -z)
else
  while IFS= read -r rel; do
    [ -n "${rel}" ] || continue
    case "${rel}" in
      *.gd)
        abs="${REPO_ROOT}/${rel}"
        if [ -f "${abs}" ] && [[ "${abs}" == "${PROJECT_DIR}/"* ]]; then
          SCRIPTS+=("${abs}")
        fi
        ;;
    esac
  done < <({
    git -C "${REPO_ROOT}" diff --name-only --diff-filter=ACMRT 2>/dev/null || true
    git -C "${REPO_ROOT}" diff --cached --name-only --diff-filter=ACMRT 2>/dev/null || true
    git -C "${REPO_ROOT}" ls-files --others --exclude-standard 2>/dev/null || true
  } | sort -u)
fi

COUNT="${#SCRIPTS[@]}"
if [ "${COUNT}" -eq 0 ]; then
  refresh_repo_map
  echo "VERIFY OK (0 scripts)"
  exit 0
fi

FAILED=0
for abs_path in "${SCRIPTS[@]}"; do
  rel_path="${abs_path#"${PROJECT_DIR}/"}"
  res_path="res://${rel_path}"
  set +e
  OUT="$("${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --check-only --script "${res_path}" 2>&1)"
  RC=$?
  set -e
  MATCHED="$(printf '%s\n' "${OUT}" | grep -E "${ERR_PATTERN}" || true)"
  if [ -n "${MATCHED}" ]; then
    printf '%s\n' "${MATCHED}"
    FAILED=1
  elif [ "${RC}" -ne 0 ]; then
    echo "FAIL: ${res_path} (exit ${RC})"
    FAILED=1
  fi
done

if [ "${FAILED}" -ne 0 ]; then
  exit 1
fi

refresh_repo_map
echo "VERIFY OK (${COUNT} scripts)"
