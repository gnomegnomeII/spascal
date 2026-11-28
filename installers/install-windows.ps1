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

param(
  [string]$InstallDir = "$env:LOCALAPPDATA\Programs\SPascal",
  [switch]$SkipFPC,
  [switch]$NoVSCode
)

$ErrorActionPreference = 'Stop'
$repoZip = 'https://github.com/gnomegnomeII/spascal/archive/refs/heads/main.zip'
$fpcExe = 'https://downloads.freepascal.org/fpc/dist/3.2.2/i386-win32/fpc-3.2.2.i386-win32.exe'
$work = Join-Path $env:TEMP ("spascal-install-" + [guid]::NewGuid().ToString('N'))
$repo = Join-Path $work 'spascal-main'
$fpcBin = ''

function Step($text) { Write-Host "==> $text" }

function Download($url, $target) {
  Step "downloading $url"
  Invoke-WebRequest -Uri $url -OutFile $target -UseBasicParsing
}

New-Item -ItemType Directory -Force -Path $work | Out-Null

try {
  Download $repoZip (Join-Path $work 'spascal.zip')
  Step 'extracting source'
  Expand-Archive -Path (Join-Path $work 'spascal.zip') -DestinationPath $work -Force

  $fpc = Get-Command fpc -ErrorAction SilentlyContinue
  if (-not $fpc -and -not $SkipFPC) {
    $fpcDir = Join-Path $env:LOCALAPPDATA 'Programs\FPC322'
    New-Item -ItemType Directory -Force -Path $fpcDir | Out-Null
    Download $fpcExe (Join-Path $work 'fpc-setup.exe')
    Step 'installing Free Pascal 3.2.2'
    $args = @('/VERYSILENT', '/SP-', '/NORESTART', '/DIR=' + $fpcDir)
    $p = Start-Process -FilePath (Join-Path $work 'fpc-setup.exe') -ArgumentList $args -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "fpc installer exited $($p.ExitCode)" }
    $found = Get-ChildItem -Path @('C:\FPC', $fpcDir) -Filter fpc.exe -Recurse `
      -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $found) { throw 'fpc installed but fpc.exe could not be located' }
    $fpcBin = Split-Path -Parent $found.FullName
    $env:Path = "$fpcBin;$env:Path"
  }
  if ($fpc -and ($fpcBin -eq '')) {
    $fpcBin = Split-Path -Parent $fpc.Source
  }
  if (-not (Get-Command fpc -ErrorAction SilentlyContinue)) {
    throw 'fpc not found. Install Free Pascal or rerun without -SkipFPC.'
  }
  Step ("fpc " + (& fpc -iV))

  Step 'building SPascal'
  Push-Location $repo
  try {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'tools\build.ps1')
    if ($LASTEXITCODE -ne 0) { throw 'build failed' }
  } finally { Pop-Location }

  Step "installing to $InstallDir"
  New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'bin') | Out-Null
  New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'runtime') | Out-Null
  New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'lib\std') | Out-Null
  New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'lib\framework') | Out-Null
  New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'docs') | Out-Null
  New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir 'examples') | Out-Null

  Copy-Item (Join-Path $repo 'bin\*') (Join-Path $InstallDir 'bin') -Force
  Copy-Item (Join-Path $repo 'src\runtime\*.pas') (Join-Path $InstallDir 'runtime') -Force
  Copy-Item (Join-Path $repo 'lib\std\*.pas') (Join-Path $InstallDir 'lib\std') -Force
  Copy-Item (Join-Path $repo 'lib\framework\*.pas') (Join-Path $InstallDir 'lib\framework') -Force
  Copy-Item (Join-Path $repo 'docs\*') (Join-Path $InstallDir 'docs') -Force -Recurse
  Copy-Item (Join-Path $repo 'examples\*') (Join-Path $InstallDir 'examples') -Force -Recurse
  Copy-Item (Join-Path $repo 'LICENSE') $InstallDir -Force
  Copy-Item (Join-Path $repo 'README.md') $InstallDir -Force

  $manifest = @{
    installDir = $InstallDir
    fpcBin     = $fpcBin
    installed  = (Get-ChildItem -Recurse -File $InstallDir | ForEach-Object { $_.FullName })
  }
  $manifest | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $InstallDir 'install-manifest.json')

  $binDir = Join-Path $InstallDir 'bin'
  $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
  $additions = @()
  if ($userPath -notlike "*$binDir*") { $additions += $binDir }
  if (($fpcBin -ne '') -and ($userPath -notlike "*$fpcBin*")) { $additions += $fpcBin }
  if ($additions.Count -gt 0) {
    [Environment]::SetEnvironmentVariable('Path',
      $userPath.TrimEnd(';') + ';' + ($additions -join ';'), 'User')
    $env:Path = "$env:Path;" + ($additions -join ';')
  }

  if (-not $NoVSCode) {
    $ext = Join-Path $env:USERPROFILE '.vscode\extensions\spascal'
    Step "installing VS Code extension to $ext"
    New-Item -ItemType Directory -Force -Path $ext | Out-Null
    Copy-Item (Join-Path $repo 'vscode\*') $ext -Force -Recurse
  }

  $menu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\SPascal'
  New-Item -ItemType Directory -Force -Path $menu | Out-Null
  $shell = New-Object -ComObject WScript.Shell
  foreach ($name in @('safepascal', 'spide')) {
    $exe = Join-Path $binDir ($name + '.exe')
    if (Test-Path $exe) {
      $link = $shell.CreateShortcut((Join-Path $menu ($name + '.lnk')))
      $link.TargetPath = $exe
      $link.WorkingDirectory = $InstallDir
      $link.Save()
    }
  }

  Copy-Item (Join-Path $repo 'installers\uninstall-windows.ps1') $InstallDir -Force

  Step 'verifying'
  $verifyOut = Join-Path $env:TEMP 'spascal-verify.pas'
  & (Join-Path $binDir 'safepascal.exe') (Join-Path $InstallDir 'examples\01_hello\hello.sfp') -o $verifyOut
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path $verifyOut)) {
    throw 'verification failed: translator did not produce output'
  }
  Remove-Item $verifyOut -Force -ErrorAction SilentlyContinue

  Write-Host ''
  Write-Host 'SPascal installed. Open a new terminal for PATH to update.'
  Write-Host "  compiler: $binDir\safepascal.exe"
  Write-Host "  IDE:      $binDir\spide.exe"
  Write-Host "  remove:   powershell -File `"$InstallDir\uninstall.ps1`""
} finally {
  Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}
