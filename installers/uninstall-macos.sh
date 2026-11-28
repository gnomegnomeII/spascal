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

INSTALL_DIR="${1:-${HOME}/.local/spascal}"

for profile in "$HOME/.zshrc" "$HOME/.bash_profile"; do
  if [ -f "$profile" ]; then
    python3 - "$profile" "$INSTALL_DIR" <<'PY'
import sys
path, install_dir = sys.argv[1], sys.argv[2]
with open(path, encoding='utf-8') as f:
    lines = f.readlines()
out = []
skip = False
for line in lines:
    if line.strip() == '# >>> spascal >>>':
        skip = True
        continue
    if skip:
        if line.strip() == '# <<< spascal <<<':
            skip = False
        continue
    if install_dir + '/bin' in line and line.strip().startswith('export PATH='):
        continue
    out.append(line)
with open(path, 'w', encoding='utf-8') as f:
    f.writelines(out)
PY
  fi
done

rm -rf "$HOME/.vscode/extensions/spascal"
rm -rf "$INSTALL_DIR"
echo "SPascal removed from $INSTALL_DIR"
echo 'Open a new terminal for the PATH change to take effect.'
