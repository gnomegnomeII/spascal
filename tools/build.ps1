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

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$bin = Join-Path $root 'bin'
$src = Join-Path $root 'src'
$lib = Join-Path $root 'lib'

New-Item -ItemType Directory -Force -Path $bin | Out-Null

$flags = @(
  '-Mdelphi',
  '-Sh',
  ('-Fu' + (Join-Path $src 'runtime')),
  ('-Fu' + (Join-Path $src 'compiler')),
  ('-Fu' + (Join-Path $lib 'std')),
  ('-Fu' + (Join-Path $lib 'framework')),
  ('-FU' + $bin),
  ('-FE' + $bin)
)

function U($root, $sub, $file) {
  Join-Path (Join-Path $root $sub) $file
}

$units = @(
  (U $src 'runtime' 'safeRT.pas'),
  (U $src 'runtime' 'safeStrings.pas'),
  (U $src 'runtime' 'safeArrays.pas'),
  (U $src 'runtime' 'safeErrors.pas'),
  (U $src 'runtime' 'safeConcurrency.pas'),
  (U $src 'runtime' 'safeFFI.pas'),
  (U $src 'runtime' 'safeRandom.pas'),
  (U $lib 'std' 'spCollections.pas'),
  (U $lib 'std' 'spText.pas'),
  (U $lib 'std' 'spMath.pas'),
  (U $lib 'std' 'spMaps.pas'),
  (U $lib 'std' 'spFiles.pas'),
  (U $lib 'std' 'spLogging.pas'),
  (U $lib 'framework' 'spCli.pas'),
  (U $lib 'framework' 'spEvents.pas'),
  (U $lib 'framework' 'spApp.pas'),
  (U $src 'compiler' 'spLexer.pas'),
  (U $src 'compiler' 'spSymbols.pas'),
  (U $src 'compiler' 'spAdt.pas'),
  (U $src 'compiler' 'spTranslate.pas'),
  (U $src 'compiler' 'safepascal.pas'),
  (U $src 'ide' 'spide.pas')
)

foreach ($f in $units) {
  Write-Host "fpc $f"
  & fpc @flags $f
  if ($LASTEXITCODE -ne 0) { throw "compile failed: $f" }
}

Write-Host "safepascal built in $bin"
