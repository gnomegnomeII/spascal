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
$compiler = Join-Path (Join-Path $root 'bin') 'safepascal.exe'
if (-not (Test-Path $compiler)) { throw "build first: tools/build.ps1" }

$examples = Join-Path $root 'examples'
$cases = @(
  @{ file='01_hello\hello.sfp';      needle='TShortStr' },
  @{ file='02_arena\arena.sfp';      needle='SafeAlloc' },
  @{ file='03_own\own.sfp';          needle='SafeFreeMem' },
  @{ file='04_option\option.sfp';    needle='TOpt<Integer>' },
  @{ file='05_arrays\arrays.sfp';    needle='TSlice<Integer>' },
  @{ file='06_adt\adt.sfp';          needle='CheckSumTag' },
  @{ file='07_errors\errors.sfp';    needle='on E: ESpError do' },
  @{ file='08_threads\threads.sfp';  needle='TSafeThread.Create' },
  @{ file='09_ffi\ffi.sfp';          needle='UnsafeEnter' },
  @{ file='10_random\random.sfp';    needle='TRng' }
)

$failed = 0
foreach ($c in $cases) {
  $input = Join-Path $examples $c.file
  $output = [IO.Path]::ChangeExtension($input, '.pas')
  & $compiler $input -o $output | Out-Null
  if ($LASTEXITCODE -ne 0) { Write-Host "FAIL compile $($c.file)"; $failed++; continue }
  $text = Get-Content -Raw $output
  if ($text -notlike "*$($c.needle)*") { Write-Host "FAIL missing $($c.needle) in $($c.file)"; $failed++; continue }
  Write-Host "ok   $($c.file)"
}

Write-Host "failures: $failed"
if ($failed -gt 0) { exit 1 }
