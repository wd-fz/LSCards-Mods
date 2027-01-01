// Run after build.dart --probe. The manifest binds every illustration to its
// actual pack ID, including legacy cards, choice products and headquarters.
const fs = require('node:fs')
const { createHash } = require('node:crypto')
const { createCanvas, loadImage } = require('@napi-rs/canvas')
const { choose } = require('./subjects.cjs')
const root = 'draft/collection/'
const config = {
  wwi: [232, 82],
  wwii: [224, 69],
  wwiii: [224, 62],
  three: [224, 70],
  scp: [232, 83],
  mc: [232, 87],
}
const sha = (buffer) => createHash('sha256').update(buffer).digest('hex')
const pi = Math.PI,
  tau = 2 * pi,
  white = '#ffefd0'
let g
// Keep the existing faction emblems unchanged.
function oval(x, y, a, b, c, angle = 0) {
  g.fillStyle = c
  g.beginPath()
  g.ellipse(x, y, a, b, angle, 0, tau)
  g.fill()
}
function dot(x, y, s, c) {
  oval(x, y, s, s, c)
}
function ring(x, y, s, c, width = 1, end = tau, start = 0) {
  g.strokeStyle = c
  g.lineWidth = width
  g.beginPath()
  g.arc(x, y, s, start, end)
  g.stroke()
}
function poly(c, ...p) {
  g.beginPath()
  g.moveTo(p[0], p[1])
  for (let i = 2; i < p.length; i += 2) g.lineTo(p[i], p[i + 1])
  g.closePath()
  g.fillStyle = c
  g.fill()
}
function at(x, y, angle, s, fn) {
  g.save()
  g.translate(x, y)
  g.rotate(angle)
  g.scale(s, s)
  fn()
  g.restore()
}
function star(x, y, n, r1, r2, color, angle = -pi / 2) {
  const p = []
  for (let i = 0; i < 2 * n; i++)
    p.push(
      x + Math.cos(angle + (i * pi) / n) * (i % 2 ? r1 : r2),
      y + Math.sin(angle + (i * pi) / n) * (i % 2 ? r1 : r2),
    )
  poly(color, ...p)
}
function symbol(n, color, inner, variant) {
  const count = 3 + (n % 5)
  star(0, 0, count, 29, 31, color)
  star(0, 0, count, 24, 27, inner)
  if (variant === 0) star(0, 0, count, 9, 21, color, pi / 2)
  if (variant === 1) {
    ring(0, 0, 15, color, 3)
    dot(0, 0, 6, color)
  }
  if (variant === 2)
    for (let i = -1; i <= 1; i++)
      poly(color, -15, i * 9, 0, i * 9 - 7, 15, i * 9, 15, i * 9 + 4, 0, i * 9 - 2, -15, i * 9 + 4)
  if (variant === 3) {
    poly(color, 0, -19, 13, -6, 0, 17, -13, -6)
    dot(0, -4, 6, inner)
  }
}

function insignia(factions) {
  for (const [i, f] of factions.entries()) {
    const icon = createCanvas(128, 128)
    g = icon.getContext('2d')
    at(64, 64, 0, 1.95, () => symbol(i, white, '#192633', i % 4))
    fs.writeFileSync(root + f.id + '.png', icon.toBuffer('image/png'))
  }
}

const palettes = {
  wwi: ['#f0cf88', '#afcbe5', '#c58346', '#ec934f', '#eed3ad'],
  wwii: ['#f9d894', '#bbcad4', '#efa35b', '#ff7428', '#ffc684'],
  wwiii: ['#a3e1fa', '#70aba8', '#548ec3', '#f78846', '#edac74'],
  three: ['#e26c44', '#9b9fea', '#58dcef', '#ffdf91', '#3a94ed'],
  mc: ['#ffd877', '#f7b555', '#9eda9b', '#a0d5ff', '#ffbfb5'],
  scp: ['#ff4436', '#4abbcb', '#68aeff', '#aaa0dc', '#ffac53'],
}
function rng(seed) {
  const buffer = createHash('sha256').update(seed).digest()
  let state = buffer.readUInt32LE()
  return (max = 1) => {
    state = (state + 0x6d2b79f5) | 0
    let z = Math.imul(state ^ (state >>> 15), state | 1)
    z ^= z + Math.imul(z ^ (z >>> 7), z | 61)
    return (((z ^ (z >>> 14)) >>> 0) * max) / 4294967296
  }
}
function climate(key, c, m, r) {
  const n = c.name + ' ' + c.alias
  if (/寒|冰|雪|冻|极地|霜|高山|冬/.test(n)) return 'snow'
  if (/沙漠|沙丘|戈壁|沙地|北非|埃及|沙尘|沙风|托布鲁克/.test(n)) return 'sand'
  if (/火龙|熔|下界|烈焰|火焰|地狱|烈火|炮击|燃烧|爆炸|喷火|放火|火山|火力|集火/.test(n)) return 'fire'
  if (key == 'three' || /末地|星际|宇宙|星云/.test(n)) return 'stars'
  if (m.startsWith('tide:')) return 'water'
  if (key == 'mc' && /暮色|灵魂|魔法|虚空|幻影|巫|龙|传送门/.test(n)) return 'magic'
  if (key == 'scp') return /收容失效|紧急|警报|失控|威胁|混沌|keter/.test(n) ? 'alarm' : 'indoor'
  if (key == 'mc') return 'wild'
  return ['sun', 'sun', 'overcast', 'fog', 'rain', 'dusk'][Math.floor(r(6))]
}
const weather = {
  snow: '#bbe2fa',
  sand: '#ffd385',
  fire: '#ff7435',
  alarm: '#f6192d',
  magic: '#bc8aff',
  water: '#64edfb',
  rain: '#88b4df',
  dusk: '#fa7f48',
  fog: '#d4e5ed',
  overcast: '#a9c6de',
}
function paint(key, c, m, img, w, h) {
  const i = Number(m.split(':')[1]),
    cw = img.width / 6,
    ch = img.height / 6
  const r = rng(key + '/' + c.id)
  const mode = climate(key, c, m, r)
  // Keep centre detail clear of badges and leave a bleed around all four edges.
  const growth = c.id.startsWith('fauna.') ? Number(c.id.at(-1)) : 0
  const zoom = growth ? 1 + (growth - 1) * 0.068 + r(0.033) : 1 + Math.pow(r(), 1.35) * 0.225
  const sw = (cw - 12) / zoom,
    sh = sw * 0.75
  const sx = (i % 6) * cw + 6 + (cw - sw - 12) * (0.1 + r(0.8))
  const sy = Math.floor(i / 6) * ch + 4.5 + (ch - sh - 9) * (0.15 + r(0.7))
  const flip = c.kind != 'headquarters' && (growth ? growth % 2 === 0 : r() < 0.5)
  g.save()
  if (flip) {
    g.translate(w, 0)
    g.scale(-1, 1)
  }
  g.imageSmoothingQuality = 'medium'
  g.drawImage(img, sx, sy, sw, sh, 0, 0, w, h)
  g.restore()

  // A transparent directional glaze and drifting pigment on the finished
  // painting. No type, UI frame or symbols are baked into the picture.
  const accent = weather[mode] || palettes[key][Math.floor(r(palettes[key].length))]
  const x = r() < 0.5 ? r(0.4) : 1 - r(0.4),
    y = r(0.52)
  const cold = ['snow', 'rain', 'water', 'overcast', 'fog', 'stars', 'magic'].includes(mode)
  const shadow = cold ? '#0a1f3e' : '#30212c'
  g.globalCompositeOperation = 'multiply'
  let wash = g.createLinearGradient(x * w, 0, (1 - x) * w, h)
  wash.addColorStop(0, shadow + '00')
  wash.addColorStop(0.6, shadow + '0b')
  wash.addColorStop(1, shadow + (r() < 0.5 ? '81' : '51'))
  g.fillStyle = wash
  g.fillRect(0, 0, w, h)
  g.globalCompositeOperation = 'screen'
  const scale = w * (0.46 + r(0.46))
  wash = g.createRadialGradient(x * w, y * h, 0, x * w, y * h, scale)
  wash.addColorStop(0, accent + (mode == 'alarm' ? '94' : '79'))
  wash.addColorStop(0.37, accent + '34')
  wash.addColorStop(1, accent + '00')
  g.fillStyle = wash
  g.globalAlpha = 0.55 + r(0.45)
  g.fillRect(0, 0, w, h)
  if (mode == 'fog' || mode == 'sand' || mode == 'snow' || mode == 'water') {
    wash = g.createLinearGradient(0, h * 0.47, 0, h)
    wash.addColorStop(0, accent + '00')
    wash.addColorStop(1, accent + '5a')
    g.fillStyle = wash
    g.fillRect(0, 0, w, h)
  }
  const count =
    { snow: 78, sand: 65, fire: 63, water: 23, rain: 105, magic: 27, stars: 48, wild: 14, indoor: 10 }[
      mode
    ] || 19
  const drift = r(0.9) - 0.45
  for (let j = 0; j < count; ++j) {
    const a = r(w),
      b = r(h)
    if (Math.abs(a / w - 0.5) < 0.22 && Math.abs(b / h - 0.5) < 0.25) continue
    g.globalAlpha = 0.14 + r(0.64)
    const ink = r(1) < 0.68 ? accent : '#ffffef'
    const s = r() ** 3
    if (mode == 'rain' || mode == 'fire') {
      const len = mode == 'rain' ? 3 + r(9) : 0.5 + r(3)
      g.strokeStyle = ink
      g.globalAlpha *= mode == 'rain' ? 0.39 : 0.9
      g.lineWidth = 0.35 + s
      g.beginPath()
      g.moveTo(a, b)
      g.lineTo(a + drift * len, b + len)
      g.stroke()
    } else if (mode == 'water' && s > 0.68) ring(a, b, s * 2, ink, 0.6)
    else oval(a, b, 0.24 + s * (mode == 'snow' ? 1.5 : 1), 0.25 + s * 0.48, ink, drift)
  }
  return { mood: mode, flip, zoom: +zoom.toFixed(3) }
}

async function render(key) {
  const [w, initial] = config[key],
    h = w * 0.75
  const input = fs.readFileSync(root + key + '.paint.json')
  const cards = JSON.parse(input)
  const data = JSON.parse(fs.readFileSync(root + key + '.json'))
  const hints = new Map(data.cards.map((v) => [v.rule.id, v]))
  insignia(data.factions)
  const canvas = createCanvas(w * 8, h * 8)
  g = canvas.getContext('2d')
  const index = { source: sha(input), size: [w, h], cells: [], sheets: [] }
  const masters = new Map(),
    recent = []
  let total = 0,
    q = initial
  const limit = 23_480_000
  for (let start = 0; start < cards.length; start += 64) {
    g.fillStyle = '#152335'
    g.fillRect(0, 0, 8 * w, 8 * h)
    const rows = cards.slice(start, start + 64)
    for (const [j, c] of rows.entries()) {
      const motif = choose(key, c, hints.get(c.id), rng('subject/' + key + '/' + c.id), recent)
      if (!/^[a-z]+:([0-9]|[12][0-9]|3[0-5])$/.test(motif)) throw Error(c.id + ' ' + motif)
      const family = motif.split(':')[0]
      if (!masters.has(family)) {
        const image = await loadImage(__dirname + '/oils/' + family + '.png')
        if (image.width * 3 !== image.height * 4) throw Error('bad ratio: ' + family)
        masters.set(family, image)
      }
      g.save()
      g.translate((j % 8) * w, Math.floor(j / 8) * h)
      g.beginPath()
      g.rect(0, 0, w, h)
      g.clip()
      const details = paint(key, c, motif, masters.get(family), w, h)
      g.restore()
      index.cells.push({ id: c.id, motif, ...details })
    }
    // Track remaining bytes per card to stay under the 24 MiB package limit.
    const target = ((limit - total) * rows.length) / (cards.length - start)
    let buf = canvas.encodeSync('webp', q)
    const extra = Math.min((limit - total - target) * 0.1, target * 0.19)
    while (buf.length > target + extra && q > 16) {
      q = Math.max(16, Math.floor(q * (target / buf.length) ** 1.15))
      buf = canvas.encodeSync('webp', q)
    }
    const id = String(start / 64).padStart(3, '0')
    fs.writeFileSync(root + key + '-oil-' + id + '.webp', buf)
    index.sheets.push({ sha: sha(buf), bytes: buf.length, quality: q })
    total += buf.length
    q = Math.min(89, Math.max(23, Math.round(q * (target / buf.length) ** 0.85)))
  }
  if (total > limit) throw Error('Artwork too large ' + key + ': ' + total)
  fs.writeFileSync(root + key + '.oil.json', JSON.stringify(index))
  console.log(
    key,
    cards.length,
    'cards,',
    new Set(index.cells.map((c) => c.motif)).size,
    'subjects,',
    total,
    'bytes',
  )
}
async function run() {
  const keys = process.argv.slice(2)
  for (const key of keys.length ? keys : Object.keys(config)) await render(key)
}
run().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
