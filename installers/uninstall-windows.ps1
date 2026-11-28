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
$installDir = Split-Path -Parent $PSCommandPath
$manifestPath = Join-Path $installDir 'install-manifest.json'

if (Test-Path $manifestPath) {
  $m = Get-Content -Raw $manifestPath | ConvertFrom-Json
  $installDir = $m.installDir
}

$binDir = Join-Path $installDir 'bin'
$removeDirs = @($binDir)
if ((Test-Path $manifestPath) -and $m.fpcBin) {
  $removeDirs += $m.fpcBin
}
$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
$parts = $userPath -split ';' | Where-Object { $_ -and ($removeDirs -notcontains $_) }
if (($parts -join ';') -ne $userPath) {
  [Environment]::SetEnvironmentVariable('Path', ($parts -join ';'), 'User')
}

$menu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\SPascal'
Remove-Item $menu -Recurse -Force -ErrorAction SilentlyContinue

$ext = Join-Path $env:USERPROFILE '.vscode\extensions\spascal'
Remove-Item $ext -Recurse -Force -ErrorAction SilentlyContinue

Remove-Item $installDir -Recurse -Force
Write-Host "SPascal removed from $installDir"
Write-Host 'Open a new terminal for the PATH change to take effect.'
