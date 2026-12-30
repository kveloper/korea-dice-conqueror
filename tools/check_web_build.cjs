// Check the actual Pages artifact, including the assembled browser script.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const { Script } = require('node:vm')

const root = path.join(__dirname, '..')
const site = path.join(root, 'build', 'korea-dice-conqueror')
assert.deepEqual(fs.readdirSync(site), ['index.html'])
const html = fs.readFileSync(path.join(site, 'index.html'), 'utf8')
assert.match(html, /^<!doctype html>/i)
assert.doesNotMatch(html, /@@[\w.]+@@/)
for (const match of html.matchAll(/(?:\b(?:href|src)\s*=|\burl\()\s*["']?([^"'\s)]+)/gi)) {
  assert.ok(match[1].startsWith('data:'), 'Unexpected resource path: ' + match[1].slice(0, 100))
}

const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/gi)]
assert.equal(scripts.length, 1)
new Script(scripts[0][1], { filename: 'index.html' })

// Compare parsed values, since Python may emit e.g. 10.0 where JS emits 10.
const lines = scripts[0][1].split('\n')
for (const [file, prefix] of [
  ['board.json', 'const {tiles,sea,dokdo} = '],
  ['atlas.json', 'const facts = '],
]) {
  const line = lines.find(s => s.startsWith(prefix))
  assert.ok(line, `Missing data: ${file}`)
  assert.deepEqual(JSON.parse(line.slice(prefix.length)), require(path.join(root, file)), file)
}

for (const [file, mime] of Object.entries({
  'icon.svg': 'image/svg+xml',
  'title.png': 'image/png',
  'font.ttf': 'font/ttf',
  'click.wav': 'audio/wav',
  'roll.wav': 'audio/wav',
  'capture.wav': 'audio/wav',
})) {
  const data = fs.readFileSync(path.join(root, file), 'base64')
  assert.ok(data && html.includes(`data:${mime};base64,${data}`), `Missing asset: ${file}`)
}
console.log('PASS: self-contained index.html')
