import { readFileSync } from 'node:fs';
import { parseEnv } from 'node:util';

const envFile = process.argv[2];
if (envFile) {
  Object.assign(process.env, parseEnv(readFileSync(envFile, 'utf8')));
}

await import('../dist/main.js');
