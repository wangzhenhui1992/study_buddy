#!/usr/bin/env node
// Render the original app vector for Android density buckets and the Web manifest.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const app = fileURLToPath(new URL('../app/', import.meta.url));
const source = readFileSync(join(app, 'branding/starlight.svg'), 'utf8');
const check = process.argv.includes('--check');
const out = join(app, 'build/branding');
mkdirSync(out, {recursive: true});
const work = mkdtempSync(join(out, 'icons-'));
const res = 'android/app/src/main/res';
const env = {...process.env, HOME: work, XDG_CACHE_HOME: work, INKSCAPE_PROFILE_DIR: join(work, 'profile')};

// The Android adaptive foreground has a 66 dp safe circle inside 108 dp.
// Maskable Web icons have a smaller 10% inset on each side.
const scale = (svg, factor) => svg.replace('<g id="mark"',
  '<g id="mark" transform="translate(256 256) scale(' + factor + ') translate(-256 -256)"');
const adaptive = scale(source.replace(/<g id="sky">[\s\S]*?(?=<g id="mark")/, ''), 0.64);
const maskable = scale(source.replace('rx="110"', 'rx="0"'), 0.80);
const variants = {standard: source, adaptive, maskable};
for (const [name, svg] of Object.entries(variants)) writeFileSync(join(work, name + '.svg'), svg);
let count = 0;
function render(target, pixels, kind = 'standard') {
  const path = join(app, target);
  const preview = join(work, kind + '-' + pixels + '.png');
  execFileSync('inkscape', [join(work, kind + '.svg'), '--export-filename=' + preview,
    '--export-width=' + pixels], {env, stdio: 'pipe'});
  const png = readFileSync(preview);
  assert.equal(png.readUInt32BE(16), pixels);
  assert.equal(png.readUInt32BE(20), pixels);
  if (check) {
    assert.ok(png.equals(readFileSync(path)), '图标与矢量源不一致 ' + target);
  } else {
    mkdirSync(dirname(path), {recursive: true});
    writeFileSync(path, png);
  }
  count++;
}

for (const [density, factor] of Object.entries({
  mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4,
})) {
  render(res + '/mipmap-' + density + '/ic_launcher.png', 48 * factor);
  render(res + '/drawable-' + density + '/ic_foreground.png', 108 * factor, 'adaptive');
}
for (const pixels of [192, 512]) {
  render('web/icons/Icon-' + pixels + '.png', pixels);
  render('web/icons/Icon-maskable-' + pixels + '.png', pixels, 'maskable');
}
render('web/favicon.png', 48);
console.log('PASS', count, 'Android and Web icons');
