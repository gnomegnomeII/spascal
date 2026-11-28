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

# SPascal for VS Code

Syntax colouring, completion, hover notes and compiler errors for `.sfp` files.

## Install

Copy this `vscode` folder into your extensions directory:

```
 Windows: %USERPROFILE%\.vscode\extensions\spascal
 Linux:   ~/.vscode/extensions/spascal
 macOS:   ~/.vscode/extensions/spascal
```

Restart VS Code. Open any `.sfp` file and the language mode should read
`SPascal`. If it does not, pick it from the language selector.

To make a `.vsix`:

```
npm install -g @vscode/vsce
cd vscode
vsce package
code --install-extension spascal-0.1.0.vsix
```

## Point it at the compiler

The extension calls `safepascal` by default. Set `spascal.compilerPath` to the
full path if the binary is not on your PATH:

```json
{
  "spascal.compilerPath": "C:/path/to/spascal/bin/safepascal.exe"
}
```

Other settings:

| Setting | Default | What it does |
| --- | --- | --- |
| `spascal.validateOnChange` | `true` | Run the translator as you type. |
| `spascal.errorDelay` | `500` | Debounce in milliseconds. |
| `spascal.checkGeneratedPascal` | `false` | Also run `fpc` on the translated Pascal. |
| `spascal.runtimePath` | `""` | Runtime unit directory for the `fpc` pass. |

## Error messages

The compiler prints `file:line:col: error: message`. The extension turns those
into squiggles in the Problems panel. With `checkGeneratedPascal` on, `fpc`
errors from the translated `.pas` are also shown, with the generated line
number in the message.

Commands:

- **SPascal: Build** — translate and compile with `fpc`, output in the SPascal channel.
- **SPascal: Check Errors** — refresh diagnostics for the current file.
