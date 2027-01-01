// Re-open the actual WebP payloads, so checking only manifest references or
// pre-compression pixels cannot hide a blank, repeated or damaged card.
const fs = require('node:fs')
const { createHash } = require('node:crypto')
const { loadImage, createCanvas } = require('@napi-rs/canvas')
const assert = require('node:assert/strict')
const base = 'draft/collection/'
const sha = (b) => createHash('sha256').update(b).digest('hex')
const cardsSeen = new Set(),
  motifs = new Set(),
  pixels = new Map()
const stats = {}
const landmarks = {
  'wwi.fr.u013': 'front:11',
  'china.sabre': 'asia:3',
  'china.tigers': 'asia:18',
  'wwiii.cn.u060': 'wwiii:27',
  'case.005': 'relics:0',
  'scp.c018': 'squad:2',
  'fauna.26.4.1': 'wild:19',
  'three.cosmos.u013': 'orbit:2',
  'three.wander.u013': 'orbit:12',
}
function checkSubject(key, row, motif) {
  if (Object.hasOwn(landmarks, row.id)) assert.equal(motif, landmarks[row.id], row.name)
  const [source, cell] = motif.split(':')
  if (['wwi', 'wwii', 'wwiii'].includes(key)) {
    const era = ['wwi', 'wwii', 'wwiii'].indexOf(key)
    if (['wings', 'armour'].includes(source) && row.id.startsWith(key + '.'))
      assert.equal(Math.floor(Number(cell) / 12), era, row.name)
    if (/\.study[12]\.p[01]$/.test(row.id))
      assert(
        !['plans:35', 'relief:35', 'relief:6', 'wwiii:10'].includes(motif),
        'Product used research art: ' + row.id,
      )
  }
}
async function check(key) {
  const data = fs.readFileSync(base + key + '.paint.json')
  const rows = JSON.parse(data)
  const {
    cells,
    sheets,
    size: [w, h],
    source,
  } = JSON.parse(fs.readFileSync(base + key + '.oil.json'))
  assert.equal(source, sha(data))
  assert.equal(w * 3, h * 4)
  assert.equal(rows.length, cells.length)
  assert.equal(sheets.length, Math.ceil(rows.length / 64))
  const ctx = createCanvas(w * 8, h * 8).getContext('2d')
  const active = new Set()
  for (const [i, info] of sheets.entries()) {
    const file = key + '-oil-' + String(i).padStart(3, '0') + '.webp'
    const buffer = fs.readFileSync(base + file)
    assert.equal(sha(buffer), info.sha, file)
    const picture = await loadImage(buffer)
    assert.equal(picture.width, w * 8)
    assert.equal(picture.height, h * 8)
    ctx.drawImage(picture, 0, 0)
    const raw = ctx.getImageData(0, 0, w * 8, h * 8).data
    for (let j = 0; j < 64 && i * 64 + j < cells.length; ++j) {
      const pos = i * 64 + j
      const { id, motif } = cells[pos]
      assert.equal(rows[pos].id, id)
      checkSubject(key, rows[pos], motif)
      assert(!cardsSeen.has(id), id)
      cardsSeen.add(id)
      motifs.add(motif)
      active.add(motif)
      let min = 255,
        max = 0
      const digest = createHash('sha256')
      for (let y = 0; y < h; y++) {
        const start = 4 * (8 * w * (Math.floor(j / 8) * h + y) + (j % 8) * w)
        const line = raw.subarray(start, start + w * 4)
        digest.update(line)
        if (y % 4) continue
        for (let x = 0; x < w * 4; x += 16) {
          const b = (line[x] + line[x + 1] + line[x + 2]) / 3
          min = Math.min(min, b)
          max = Math.max(max, b)
        }
      }
      assert(max - min > 28, 'Blank: ' + id)
      const hash = digest.digest('hex')
      assert(!pixels.has(hash), id + ' repeated ' + pixels.get(hash))
      pixels.set(hash, id)
    }
  }
  stats[key] = { cards: rows.length, subjects: active.size, plates: sheets.length, width: w, height: h }
  console.log(key, stats[key])
}
async function run() {
  for (const key of ['wwi', 'wwii', 'wwiii', 'mc', 'scp', 'three']) await check(key)
  for (const id of Object.keys(landmarks)) assert(cardsSeen.has(id), id)
  stats.all = { subjects: motifs.size, cards: cardsSeen.size, distinct: pixels.size }
  console.log('all', stats.all)
  fs.writeFileSync(base + 'audit.json', JSON.stringify(stats, null, 2))
}
run().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
