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
  '-Fu' + (Join-Path $src 'runtime'),
  '-Fu' + (Join-Path $src 'compiler'),
  '-Fu' + (Join-Path $lib 'std'),
  '-FU' + $bin,
  '-FE' + $bin
)

$units = @(
  (Join-Path $src 'runtime' 'safeRT.pas'),
  (Join-Path $src 'runtime' 'safeStrings.pas'),
  (Join-Path $src 'runtime' 'safeArrays.pas'),
  (Join-Path $src 'runtime' 'safeErrors.pas'),
  (Join-Path $src 'runtime' 'safeConcurrency.pas'),
  (Join-Path $src 'runtime' 'safeFFI.pas'),
  (Join-Path $src 'compiler' 'spLexer.pas'),
  (Join-Path $src 'compiler' 'spSymbols.pas'),
  (Join-Path $src 'compiler' 'spAdt.pas'),
  (Join-Path $src 'compiler' 'spTranslate.pas'),
  (Join-Path $src 'compiler' 'safepascal.pas'),
  (Join-Path $lib 'std' 'spCollections.pas'),
  (Join-Path $lib 'std' 'spText.pas')
)

foreach ($f in $units) {
  Write-Host "fpc $f"
  & fpc @flags $f
  if ($LASTEXITCODE -ne 0) { throw "compile failed: $f" }
}

Write-Host "safepascal built in $bin"
