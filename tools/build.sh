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
root="$(cd "$(dirname "$0")/.." && pwd)"
bin="$root/bin"
mkdir -p "$bin"

flags=(-Mdelphi -Sh -Fu"$root/src/runtime" -Fu"$root/src/compiler" -Fu"$root/lib/std" -Fu"$root/lib/framework" -FU"$bin" -FE"$bin")

units=(
  "$root/src/runtime/safeRT.pas"
  "$root/src/runtime/safeStrings.pas"
  "$root/src/runtime/safeArrays.pas"
  "$root/src/runtime/safeErrors.pas"
  "$root/src/runtime/safeConcurrency.pas"
  "$root/src/runtime/safeFFI.pas"
  "$root/src/runtime/safeRandom.pas"
  "$root/lib/std/spCollections.pas"
  "$root/lib/std/spText.pas"
  "$root/lib/std/spMath.pas"
  "$root/lib/std/spMaps.pas"
  "$root/lib/std/spFiles.pas"
  "$root/lib/std/spLogging.pas"
  "$root/lib/framework/spCli.pas"
  "$root/lib/framework/spEvents.pas"
  "$root/lib/framework/spApp.pas"
  "$root/src/compiler/spLexer.pas"
  "$root/src/compiler/spSymbols.pas"
  "$root/src/compiler/spAdt.pas"
  "$root/src/compiler/spTranslate.pas"
  "$root/src/compiler/safepascal.pas"
  "$root/src/ide/spide.pas"
)

for f in "${units[@]}"; do
  echo "fpc $f"
  fpc "${flags[@]}" "$f"
done

echo "safepascal built in $bin"
