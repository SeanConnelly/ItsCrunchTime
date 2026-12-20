// Names used and not declared, imports that do not exist, and leftovers, in src/web/js. node src/tools/check-names.mjs [dir]
// Uses TypeScript's checker (npm install typescript, or HR_TYPESCRIPT: the folder of the package). Fails when it cannot run.
import { createRequire } from 'node:module'; import { readdirSync } from 'node:fs'; import { resolve, join } from 'node:path';
const ts = createRequire(import.meta.url)(process.env.HR_TYPESCRIPT || 'typescript');
const dir = resolve(process.argv[2] || 'src/web/js'), files = readdirSync(dir).filter(f => f.endsWith('.js')).map(f => join(dir, f));
if (!files.length) { console.error('No scripts in ' + dir); process.exit(2); }
const options = { allowJs: true, checkJs: true, noEmit: true, noUnusedLocals: true, target: ts.ScriptTarget.ESNext, module: ts.ModuleKind.ESNext, moduleResolution: ts.ModuleResolutionKind.Bundler, lib: ['lib.esnext.d.ts', 'lib.dom.d.ts', 'lib.dom.iterable.d.ts'], types: [] };
const program = ts.createProgram(files, options), setup = [...program.getOptionsDiagnostics(), ...program.getGlobalDiagnostics()];
if (setup.length) { console.error('The check could not run: ' + setup.map(d => ts.flattenDiagnosticMessageText(d.messageText, ' ')).join('; ')); process.exit(2); }
const WANTED = new Set([2304, 2305, 2307, 2448, 2552, 2724, 18004, 6133, 6192]), found = [];
for (const f of program.getSourceFiles().filter(f => files.some(x => resolve(f.fileName) === x))) for (const d of [...program.getSyntacticDiagnostics(f), ...program.getSemanticDiagnostics(f)]) if (d.code < 2000 || WANTED.has(d.code)) { const at = f.getLineAndCharacterOfPosition(d.start); found.push(`${f.fileName.split('/').at(-1)}:${at.line + 1} ${ts.flattenDiagnosticMessageText(d.messageText, ' ')}`); }
console.log(found.length ? found.join('\n') : `${files.length} scripts, every name is declared`); process.exit(found.length ? 1 : 0);
