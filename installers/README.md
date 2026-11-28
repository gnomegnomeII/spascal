<!--
Copyright 2026 De gnomesky
Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
-->

# SPascal installers

Two installers, one for each desktop system. Both pull the source from GitHub,
install Free Pascal if it is missing, build the compiler and IDE, put the files
in a user-writable directory, add `bin` to your PATH and drop the VS Code
extension into place. Both finish by translating an example, so a failed build
does not get reported as success.

## Windows

Double-click `install.bat`, or run it from a terminal:

```
installers\install.bat
```

It installs to `%LOCALAPPDATA%\Programs\SPascal`. No administrator rights are
needed. Free Pascal 3.2.2 is downloaded and installed quietly into a temporary
folder if `fpc` is not already on PATH. Start Menu shortcuts for `safepascal`
and `spide` are created. Open a new terminal afterwards.

Options:

```
install-windows.ps1 -InstallDir D:\Tools\SPascal
install-windows.ps1 -SkipFPC
install-windows.ps1 -NoVSCode
```

Remove it with:

```
powershell -File "%LOCALAPPDATA%\Programs\SPascal\uninstall.ps1"
```

## macOS

```
bash installers/install.sh
```

or:

```
chmod +x installers/install-macos.sh
./installers/install-macos.sh
```

It installs to `~/.local/spascal`. Homebrew is installed if it is missing, then
used to install `fpc`. A PATH line is added to `~/.zshrc` and
`~/.bash_profile` between `spascal >>>` markers. Open a new terminal, or run
`source ~/.zshrc`.

Options:

```
./install-macos.sh --install-dir /opt/spascal
./install-macos.sh --skip-fpc
./install-macos.sh --no-vscode
```

Remove it with:

```
~/.local/spascal/uninstall.sh
```

## What you get

```
bin/safepascal        translator and build driver
bin/spide             full-screen IDE
runtime/*.pas         runtime units used by generated code
lib/std/*.pas         standard library units
lib/framework/*.pas   CLI, event bus and application shell
docs/                 language, build and library notes
examples/             ten sample programs
```

The VS Code extension is installed separately into your extensions folder.

## IDE

Run `spide` from a terminal. Files with `.sfp` in the current folder show up on
the left. F5 builds, F6 runs, F1 lists all keys. The editor colours keywords,
safety constructs, strings, numbers and comments, and jumps to the first error
line after a failed build. It is written in Pascal and uses only FPC's `crt`
and `Process` units.
