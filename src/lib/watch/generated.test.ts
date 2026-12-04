/// <reference types="node" />
import { execFileSync } from 'node:child_process';

// The watch apps' brand and words are generated from src/theme/index.ts and
// watch-shared/copy.json. This fails when either source changed and the
// generated Swift and Kotlin were not rewritten.
it('generated watch files are up to date', () => {
  expect(() => execFileSync('node', ['scripts/gen-watch-shared.mjs', '--check'], { stdio: 'pipe' })).not.toThrow();
});
