// Copyright 2026 De gnomesky
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

'use strict';

const vscode = require('vscode');
const cp = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

let diagnostics;
let output;
let timer;

const KEYWORDS = [
  'program', 'uses', 'var', 'const', 'type', 'procedure', 'function',
  'begin', 'end', 'if', 'then', 'else', 'while', 'do', 'for', 'to',
  'downto', 'repeat', 'until', 'case', 'of', 'record', 'class', 'try',
  'except', 'finally', 'raise', 'nil', 'own', 'borrow', 'nonnull',
  'uninit', 'opt', 'checked', 'arena', 'slice', 'variant', 'shortstr',
  'fixedstr', 'cstring', 'internstr', 'utf8text', 'strview', 'shared',
  'mutex', 'thread', 'atomic', 'rng', 'unsafe', 'match', 'with', 'otherwise',
  'guard', 'defer', 'using', 'sync', 'spawn', 'join', 'catch', 'on',
  'fail', 'new', 'dispose', 'MakeRng', 'SeedRng', 'RandomInt',
  'RandomFloat', 'RandomBool', 'RandomPick', 'Shuffle'
];

const HOVER = {
  own: 'Frees the pointer at scope exit with SafeFreeMem.',
  borrow: 'Non-owning reference. Checked for liveness at routine entry.',
  nonnull: 'Checked for nil at routine entry.',
  uninit: 'Wrapped in TInit<T>. Read through InitGet or it raises.',
  opt: 'TOpt<T>. Some(v), None<T>, Unwrap(v), UnwrapOr(v, default).',
  checked: 'Bounds-checked array. Every index goes through a guard.',
  arena: 'Pool allocator. arena A do ... end arena; frees the pool.',
  slice: 'Checked snapshot range over a checked array.',
  variant: 'Tagged sum type. One subclass and helper per case.',
  match: 'Checked pattern match over a variant value.',
  sync: 'Enter a mutex, run the block, leave in a finally.',
  spawn: 'Start a parameterless procedure on a thread.',
  join: 'Wait for a thread and free it.',
  unsafe: 'Explicit raw-pointer boundary. Needs a reason string.',
  guard: 'Assign, then SafeCheck the result.',
  defer: 'Run this statement at scope exit.',
  using: 'Validate a borrowed pointer before the statement.',
  fail: 'Raise ESpError with a code and message.',
  catch: 'try/except block scoped to ESpError.',
  SafeAlloc: 'Allocate a tracked block with a type tag and optional arena.',
  SafeFreeMem: 'Free a tracked block. Double frees raise.',
  SafeCheck: 'Raise if the pointer is nil or no longer live.',
  Unwrap: 'Value of a present option. Raises on empty.',
  SharedGet: 'Locked read of a shared value.',
  SharedSet: 'Locked write of a shared value.',
  UnsafeGet: 'Read through TUnsafeRef<T>. Requires an unsafe block.',
  UnsafePut: 'Write through TUnsafeRef<T>. Requires an unsafe block.',
  'TSlice': 'Checked snapshot of arr[lo..hi], built with FromRange.',
  rng: 'TRng. Deterministic xorshift generator. Seed it yourself.',
  MakeRng: 'Create a seeded TRng.',
  SeedRng: 'Reseed a generator.',
  RandomInt: 'Inclusive random integer in [lo, hi].',
  RandomFloat: 'Random double in [0, 1).',
  RandomBool: 'Random Boolean.',
  RandomPick: 'Pick one element from a checked array.',
  Shuffle: 'Fisher-Yates shuffle of a checked array.'
};

function settings() {
  return vscode.workspace.getConfiguration('spascal');
}

function compilerPath() {
  return settings().get('compilerPath') || 'safepascal';
}

function runtimePath() {
  return settings().get('runtimePath') || '';
}

function workspaceDir(document) {
  return document.fileName ? path.dirname(document.fileName) : process.cwd();
}

function runTool(command, args, cwd) {
  return new Promise((resolve) => {
    cp.execFile(command, args, {
      cwd,
      windowsHide: true,
      maxBuffer: 4 * 1024 * 1024
    }, (error, stdout, stderr) => {
      let text = (stdout || '') + '\n' + (stderr || '');
      if (error && !stderr && error.message) {
        text += '\n' + error.message;
      }
      const code = error && typeof error.code === 'number' ? error.code : (error ? 1 : 0);
      resolve({ code, text });
    });
  });
}

function makeDiagnostic(document, line, col, message, severity) {
  const maxLine = Math.max(0, document.lineCount - 1);
  const l = Math.max(0, Math.min(line, maxLine));
  const text = document.lineAt(l).text;
  const c = Math.max(0, Math.min(col, text.length));
  const range = new vscode.Range(l, c, l, Math.max(c + 1, text.length || 1));
  const diagnostic = new vscode.Diagnostic(range, message, severity);
  diagnostic.source = 'safepascal';
  return diagnostic;
}

function parseMessages(text, document) {
  const found = [];
  const lines = (text || '').split(/\r?\n/);

  for (const line of lines) {
    let m = line.match(/^(.*?):(\d+):(\d+):\s*error:\s*(.*)$/i);
    if (m) {
      const sameFile = path.resolve(m[1]) === path.resolve(document.fileName);
      const message = sameFile ? m[4] : path.basename(m[1]) + ': ' + m[4];
      found.push(makeDiagnostic(document,
        sameFile ? Number(m[2]) - 1 : 0,
        sameFile ? Number(m[3]) - 1 : 0,
        message, vscode.DiagnosticSeverity.Error));
      continue;
    }

    m = line.match(/^(.+?)\((\d+),(\d+)\)\s+(Error|Warning|Fatal):\s*(.*)$/i);
    if (m) {
      const fromGenerated = /\.pas$/i.test(m[1]);
      const severity = /warning/i.test(m[3])
        ? vscode.DiagnosticSeverity.Warning
        : vscode.DiagnosticSeverity.Error;
      const message = fromGenerated
        ? 'generated ' + path.basename(m[1]) + ':' + m[2] + ':' + m[3] + ': ' + m[5]
        : m[5];
      found.push(makeDiagnostic(document,
        fromGenerated ? 0 : Number(m[2]) - 1,
        fromGenerated ? 0 : Number(m[3]) - 1,
        message, severity));
      continue;
    }

    m = line.match(/^ERROR:\s*(.*)$/i);
    if (m) {
      found.push(makeDiagnostic(document, 0, 0, m[1], vscode.DiagnosticSeverity.Error));
    }
  }
  return found;
}

async function validate(document) {
  if (!document || document.languageId !== 'spascal') {
    return;
  }
  if (document.uri.scheme !== 'file' || !document.fileName) {
    return;
  }

  const stamp = Date.now();
  const tmpPas = path.join(os.tmpdir(), 'spascal-' + stamp + '.pas');
  const result = await runTool(compilerPath(),
    [document.fileName, '-o', tmpPas], workspaceDir(document));

  let found = parseMessages(result.text, document);

  if (result.code === 0 && settings().get('checkGeneratedPascal')) {
    const args = ['-Mdelphi', '-FU' + os.tmpdir()];
    const rt = runtimePath();
    if (rt) {
      args.push('-Fu' + rt);
    }
    args.push(tmpPas);
    const fpcResult = await runTool('fpc', args, workspaceDir(document));
    found = found.concat(parseMessages(fpcResult.text, document));
  }

  diagnostics.set(document.uri, found);

  try { fs.unlinkSync(tmpPas); } catch (_) { /* already gone */ }
}

function scheduleCheck(document) {
  if (!settings().get('validateOnChange')) {
    return;
  }
  if (timer) {
    clearTimeout(timer);
  }
  timer = setTimeout(() => {
    timer = undefined;
    validate(document).catch((error) => {
      output.appendLine('check failed: ' + error.message);
    });
  }, settings().get('errorDelay'));
}

async function build(document) {
  if (!document || document.uri.scheme !== 'file') {
    vscode.window.showErrorMessage('Save the SPascal file before building.');
    return;
  }
  const ext = path.extname(document.fileName);
  const outFile = document.fileName.slice(0, document.fileName.length - ext.length) + '.pas';
  output.clear();
  output.show(true);
  const result = await runTool(compilerPath(),
    [document.fileName, '-o', outFile, '-c'], workspaceDir(document));
  output.appendLine(result.text.trim());
  if (result.code !== 0) {
    vscode.window.showErrorMessage('SPascal build failed. See the SPascal output.');
  } else {
    vscode.window.showInformationMessage('SPascal build finished.');
  }
  validate(document);
}

function activate(context) {
  diagnostics = vscode.languages.createDiagnosticCollection('spascal');
  output = vscode.window.createOutputChannel('SPascal');

  context.subscriptions.push(diagnostics, output);

  context.subscriptions.push(
    vscode.commands.registerCommand('spascal.build', () => {
      const editor = vscode.window.activeTextEditor;
      if (editor) {
        build(editor.document);
      }
    }),
    vscode.commands.registerCommand('spascal.check', () => {
      const editor = vscode.window.activeTextEditor;
      if (editor) {
        validate(editor.document);
      }
    })
  );

  context.subscriptions.push(
    vscode.languages.registerCompletionItemProvider('spascal', {
      provideCompletionItems() {
        return KEYWORDS.map((word) => {
          const item = new vscode.CompletionItem(word, vscode.CompletionItemKind.Keyword);
          item.detail = 'SPascal';
          return item;
        });
      }
    })
  );

  context.subscriptions.push(
    vscode.languages.registerHoverProvider('spascal', {
      provideHover(document, position) {
        const word = document.getWordRangeAtPosition(position);
        if (!word) {
          return undefined;
        }
        const name = document.getText(word);
        const text = HOVER[name];
        if (!text) {
          return undefined;
        }
        return new vscode.Hover(new vscode.MarkdownString(text));
      }
    })
  );

  context.subscriptions.push(
    vscode.workspace.onDidOpenTextDocument(scheduleCheck),
    vscode.workspace.onDidChangeTextDocument((event) => scheduleCheck(event.document)),
    vscode.workspace.onDidSaveTextDocument(scheduleCheck)
  );

  const active = vscode.window.activeTextEditor;
  if (active) {
    scheduleCheck(active.document);
  }
}

function deactivate() {
  if (timer) {
    clearTimeout(timer);
  }
}

module.exports = { activate, deactivate };
