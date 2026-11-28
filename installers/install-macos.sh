#!/usr/bin/env bash
# Copyright 2026 De gnomesky
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -euo pipefail

INSTALL_DIR="${HOME}/.local/spascal"
SKIP_FPC=0
NO_VSCODE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --install-dir) INSTALL_DIR="$2"; shift 2 ;;
    --skip-fpc) SKIP_FPC=1; shift ;;
    --no-vscode) NO_VSCODE=1; shift ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

step() { echo "==> $1"; }
REPO_ZIP='https://github.com/gnomegnomeII/spascal/archive/refs/heads/main.zip'
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

step 'downloading source'
curl -fsSL "$REPO_ZIP" -o "$TMP/spascal.zip"
unzip -q -o "$TMP/spascal.zip" -d "$TMP"
REPO="$TMP/spascal-main"

if ! command -v fpc >/dev/null 2>&1; then
  if [ "$SKIP_FPC" -eq 1 ]; then
    echo "fpc not found and --skip-fpc was given" >&2
    exit 1
  fi
  if ! command -v brew >/dev/null 2>&1; then
    step 'installing Homebrew'
    NONINTERACTIVE=1 /bin/bash -c \
      "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [ -x /opt/homebrew/bin/brew ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  fi
  step 'installing Free Pascal'
  brew install fpc
fi

if command -v brew >/dev/null 2>&1; then
  BREW_PREFIX="$(brew --prefix)"
  export PATH="$BREW_PREFIX/bin:$PATH"
fi
step "fpc $(fpc -iV)"

step 'building SPascal'
bash "$REPO/tools/build.sh"

step "installing to $INSTALL_DIR"
mkdir -p "$INSTALL_DIR/bin" "$INSTALL_DIR/runtime" "$INSTALL_DIR/lib/std" \
         "$INSTALL_DIR/lib/framework" "$INSTALL_DIR/docs" "$INSTALL_DIR/examples"
cp -R "$REPO/bin/." "$INSTALL_DIR/bin/"
cp "$REPO"/src/runtime/*.pas "$INSTALL_DIR/runtime/"
cp "$REPO"/lib/std/*.pas "$INSTALL_DIR/lib/std/"
cp "$REPO"/lib/framework/*.pas "$INSTALL_DIR/lib/framework/"
cp -R "$REPO/docs/." "$INSTALL_DIR/docs/"
cp -R "$REPO/examples/." "$INSTALL_DIR/examples/"
cp "$REPO/LICENSE" "$INSTALL_DIR/"
cp "$REPO/README.md" "$INSTALL_DIR/"
cp "$REPO/installers/uninstall-macos.sh" "$INSTALL_DIR/uninstall.sh"
chmod +x "$INSTALL_DIR/uninstall.sh"
find "$INSTALL_DIR" -type f > "$INSTALL_DIR/install-manifest.txt"

PATH_LINE="export PATH=\"$INSTALL_DIR/bin:\$PATH\""
for profile in "$HOME/.zshrc" "$HOME/.bash_profile"; do
  touch "$profile"
  if ! grep -q 'spascal >>>' "$profile"; then
    printf '\n# >>> spascal >>>\n%s\n# <<< spascal <<<\n' "$PATH_LINE" >> "$profile"
  fi
done
export PATH="$INSTALL_DIR/bin:$PATH"

if [ "$NO_VSCODE" -eq 0 ]; then
  EXT="$HOME/.vscode/extensions/spascal"
  step "installing VS Code extension to $EXT"
  mkdir -p "$EXT"
  cp -R "$REPO/vscode/." "$EXT/"
fi

step 'verifying'
"$INSTALL_DIR/bin/safepascal" \
  "$INSTALL_DIR/examples/01_hello/hello.sfp" -o "$TMP/verify.pas"
if [ ! -s "$TMP/verify.pas" ]; then
  echo 'verification failed: no output from translator' >&2
  exit 1
fi

echo ''
echo 'SPascal installed. Open a new terminal, or run:'
echo "  source \"$HOME/.zshrc\""
echo "  compiler: $INSTALL_DIR/bin/safepascal"
echo "  IDE:      $INSTALL_DIR/bin/spide"
echo "  remove:   $INSTALL_DIR/uninstall.sh"
