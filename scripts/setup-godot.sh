#!/usr/bin/env bash
set -euo pipefail

GODOT_VERSION="4.8-stable"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

resolve_godot() {
  if command -v godot >/dev/null 2>&1; then
    command -v godot
  elif [ -x "${HOME}/.local/bin/godot" ]; then
    printf '%s\n' "${HOME}/.local/bin/godot"
  else
    return 1
  fi
}

if GODOT_BIN="$(resolve_godot)"; then
  echo "godot already installed at ${GODOT_BIN}"
else
  case "$(uname -m)" in
    x86_64|amd64)
      ARCH="x86_64"
      ;;
    aarch64|arm64)
      ARCH="arm64"
      ;;
    *)
      echo "ERROR: unsupported architecture: $(uname -m)" >&2
      exit 1
      ;;
  esac

  ZIP_NAME="Godot_v${GODOT_VERSION}_linux.${ARCH}.zip"
  BIN_NAME="Godot_v${GODOT_VERSION}_linux.${ARCH}"
  URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/${ZIP_NAME}"

  TMP_DIR="$(mktemp -d /tmp/godot-setup.XXXXXX)"
  trap 'rm -rf "${TMP_DIR}"' EXIT

  echo "Downloading ${ZIP_NAME}..."
  curl -fSL "${URL}" -o "${TMP_DIR}/${ZIP_NAME}"

  if command -v unzip >/dev/null 2>&1; then
    unzip -q -o "${TMP_DIR}/${ZIP_NAME}" -d "${TMP_DIR}"
  else
    python3 -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' \
      "${TMP_DIR}/${ZIP_NAME}" "${TMP_DIR}"
  fi

  if [ ! -f "${TMP_DIR}/${BIN_NAME}" ]; then
    echo "ERROR: expected binary ${BIN_NAME} not found in archive" >&2
    exit 1
  fi

  if [ -d /usr/local/bin ] && [ -w /usr/local/bin ]; then
    GODOT_BIN="/usr/local/bin/godot"
  else
    mkdir -p "${HOME}/.local/bin"
    GODOT_BIN="${HOME}/.local/bin/godot"
  fi

  cp "${TMP_DIR}/${BIN_NAME}" "${GODOT_BIN}"
  chmod +x "${GODOT_BIN}"
  echo "Installed godot to ${GODOT_BIN}"
fi

PROJECT_FILE="$(find "${REPO_ROOT}" -maxdepth 3 -name 'project.godot' -not -path '*/.git/*' -not -path '*/.godot/*' -print -quit || true)"
if [ -n "${PROJECT_FILE}" ]; then
  PROJECT_DIR="$(dirname "${PROJECT_FILE}")"
  "${GODOT_BIN}" --headless --path "${PROJECT_DIR}" --import --quit >/dev/null 2>&1 || true
fi
