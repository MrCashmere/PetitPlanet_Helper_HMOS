import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const root = fileURLToPath(new URL('../../', import.meta.url));
const generated = new Set(['.git', '.agents', '.hvigor', '.hvigor-user', '.cxx', '.preview',
  'oh_modules', 'node_modules', 'build', '.DS_Store']);
export function walk(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry => {
    if (generated.has(entry.name)) return [];
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) return walk(file);
    return entry.isFile() ? [file] : [];
  });
}
