// Original illustrations. A sheet holds 64 independently clipped 4:3 prints.
// A card's ID seeds its own scene; pack order never changes its appearance.
const { createCanvas } = require('@napi-rs/canvas')
const fs = require('node:fs')
const root = 'draft/collection/',
  W = 208,
  H = 156,
  pi = Math.PI,
  tau = 2 * pi
let g,
  seed,
  D,
  M,
  L,
  A,
  white = '#ffefd0',
  shade = '#0c1722'
function reset(id) {
  seed = 2166136261
  for (const ch of id) seed = Math.imul(seed ^ ch.codePointAt(0), 16777619) >>> 0
}
function r(n = 1) {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
  return (seed / 4294967296) * n
}
const pick = (xs) => xs[Math.floor(r(xs.length))]
function gradient(a, b, y1 = 0, y2 = H) {
  let v = g.createLinearGradient(0, y1, 0, y2)
  v.addColorStop(0, a)
  v.addColorStop(1, b)
  return v
}
function box(x, y, w, h, c) {
  g.fillStyle = c
  g.fillRect(x, y, w, h)
}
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
function line(x, y, u, v, width, c) {
  g.strokeStyle = c
  g.lineWidth = width
  g.beginPath()
  g.moveTo(x, y)
  g.lineTo(u, v)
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
function glow(x, y, s, c) {
  const f = g.createRadialGradient(x, y, 0, x, y, s)
  f.addColorStop(0, c)
  f.addColorStop(1, c + '00')
  box(x - s, y - s, 2 * s, 2 * s, f)
}
const inks = [
  '112337 375368 a0c6c5 fdad52',
  '141f2c 526778 e1ba85 e76249',
  '1c2530 6f6463 f1d7aa e2964f',
  '1c302d 577361 bccd99 ffad47',
  '1a263c 536b95 e0ddcd f59151',
  '30212a 874937 f4b065 ffdd76',
  '132138 286378 6cd8d6 ffc86c',
  '261f43 674b88 f7a59b ffc877',
  '151734 39478f 6fccef f9d661',
  '33192d 8d3956 f17257 ffcc5f',
  '102736 3e6968 88e7b9 efd96e',
  '281d3d 644f9f cb9bef 5bfcdf',
]
function colors(i) {
  ;[D, M, L, A] = inks[i].split(' ').map((c) => '#' + c)
}
function terrain(horizon, space = false) {
  const sun = 26 + r(156),
    sy = 18 + r(52)
  box(0, 0, W, H, gradient(space ? D : M, L, 0, horizon))
  if (space) {
    for (let i = 0; i < 50; i++) dot(r(W), r(90), r(1.25), white + pick(['99', 'cc', '55']))
    const radius = 13 + r(35)
    glow(sun, sy, 2 * radius, L)
    dot(sun, sy, radius, gradient(white, M, sy - radius, sy + radius))
    dot(sun + radius * 0.16, sy + radius * 0.12, radius * 0.91, gradient(M, D, sy - radius, sy + radius))
    if (r() < 0.6) oval(sun, sy + 4, radius * 1.7, 2, white + 'be', -0.26)
  } else {
    const size = 12 + r(18)
    glow(sun, sy, 68, L)
    dot(sun, sy, size, white)
    for (let i = 0; i < 11; i++) {
      const x = r(W),
        y = r(85)
      poly(white + '45', x - 50, y + 9, x, y - 4, x + 30, y - 6, x + 9, y, x + 48, y - 2)
    }
  }
  for (let layer = 0; layer < 3; layer++) {
    const h = horizon - 20 + layer * 20,
      points = [-5, H, -5, h]
    for (let x = -5; x < W + 30; x += 21) points.push(x, h - r(30))
    poly([M + '72', M, D][layer], ...points, W + 20, H)
  }
}
function field(key, air) {
  terrain(air ? 134 : 90)
  if (!air) {
    for (let i = 0; i < 13; i++) {
      const x = r(W),
        y = 105 + r(19),
        h = 13 + r(40)
      if (key == 'wwiii' || (key == 'wwii' && i % 3 == 0)) {
        box(x, y - h, 6 + r(14), h, D)
        box(x + 3, y - h - 7, 1, 12, D)
        for (let j = 4; j < h; j += 6) box(x + 2, y - h + j, 4, 2, r() < 0.75 ? M : A)
      } else {
        box(x, y - h, 1, h, D)
        for (let j = 1; j < 4; j++)
          poly(
            D,
            x - j * 2,
            y - h + j * h * 0.23,
            x,
            y - h + (j - 1) * h * 0.17,
            x + j * 2,
            y - h + j * h * 0.23,
          )
      }
    }
    for (let i = 0; i < 26; i++) {
      const x = r(W),
        y = 105 + r(48)
      line(x, y, x - 10 - r(31), y + r(6), r(3), pick([M, L]) + '80')
    }
  }
  for (let i = 0; i < 5; i++) oval(r(W), 95 + r(43), 28 + r(34), r(12), L + '22', -0.08)
}
function troop(x, y, size, modern, small = false) {
  at(x, y, 0, size, () => {
    const coat = gradient(M, D, -36, 52)
    for (const a of [-1, 1]) {
      line(a * 9, 31, a * 22, 57, 16, D)
      line(a * 22, 57, a * 28, 81, 13, D)
    }
    poly(D, -23, -23, -9, -32, 18, -24, 28, 11, 25, 40, -30, 40)
    poly(coat, -22, -22, 8, -29, 21, -14, 17, 34, -24, 27)
    box(-33, -19, 16, 41, D)
    box(-31, -17, 10, 20, M)
    poly(D, -12, -33, -8, -53, 13, -53, 17, -37, 20, -34, 16, -32, 14, -24, -1, -22)
    poly(M, 1, -44, 15, -42, 15, -35, 6, -32)
    oval(0, -46, 18, 12, D)
    oval(-3, -50, 14, 7, M)
    line(-17, -50, -7, -55, 1.5, L)
    line(-20, -43, 22, -43, 4, D)
    if (modern) {
      box(-11, -41, 28, 8, shade)
      box(5, -40, 10, 4, A)
      box(-9, -43, 6, 14, shade)
      box(-8, -41, 4, 7, M)
      line(-23, 0, -33, -56, 1.4, D)
      box(-7, -58, 9, 9, D)
    }
    line(-20, -19, 14, 26, 5, D)
    line(10, -23, -13, 24, 4, D)
    for (let i = 0; i < 4; i++) {
      box(-20 + i * 11, 11, 9, 14, D)
      box(-20 + i * 11, 11, 9, 4, M)
    }
    line(-18, -12, -15, 7, 17, D)
    line(-15, 7, 24, -10, 14, D)
    line(-17, 5, 5, -6, 9, M)
    line(-21, -3, 59, -24, 6, shade)
    line(50, -22, 73, -28, 3, D)
    line(9, -10, 14, 2, 6, shade)
    line(17, -17, 30, -20, 4, shade)
    line(-1, -11, 53, -25, 1, L)
    if (!small) {
      box(-26, -14, 12, 6, A)
      line(27, -9, 37, -14, 8, M)
      line(-32, -17, -28, -21, 2, L)
    }
  })
}
function vehicle(key) {
  at(100, 94, -0.12 + r(0.16), 0.9 + r(0.18), () => {
    const proto = key == 'wwi'
    poly(shade, -74, -6, 53, -5, 73, 5, 47, 27, -60, 27, -77, 8)
    for (let i = 0; i < 7; i++) {
      dot(i * 17 - 58, 12, 10, M)
      dot(i * 17 - 58, 12, 7, D)
      dot(i * 17 - 58, 12, 3, M)
    }
    poly(D, -67, -22, 31, -24, 73, -4, 63, 8, -75, 4)
    poly(M, -60, -22, 32, -23, 68, -6, -31, -6)
    if (proto) {
      poly(D, -75, -22, 28, -35, 76, -16, 62, 3, -81, 7)
      poly(M, -63, -18, 30, -29, 65, -15, 50, -3, -67, 1)
      box(-18, -40, 21, 11, D)
      box(-20, -23, 38, 25, D)
      box(-19, -22, 31, 20, M)
      box(4, -21, 8, 8, D)
    } else {
      const flat = key == 'wwiii' ? 11 : 20
      poly(D, -42, -23, -31, -21 - flat, 5, -23 - flat, 28, -22)
      poly(M, -34, -26, -29, -20 - flat, 4, -21 - flat, 16, -25)
      line(-31, -21 - flat, -2, -22 - flat, 2, L)
      box(-19, -29 - flat, 15, 7, D)
      line(-29, -40, -32, -63, 1, D)
    }
    const y = proto ? -12 : -29
    line(4, y, 88, y - 12, 7, D)
    line(8, y - 3, 84, y - 14, 1.5, L)
    line(10, y, 29, y - 3, 10, D)
    line(79, y - 10, 89, y - 12, 9, D)
    box(-46, -17, 12, 7, A)
    dot(53, -3, 3, white)
    for (let i = 0; i < 5; i++) box(i * 7 - 21, -5, 4, 2, D)
  })
}
function gun() {
  at(90, 106, -0.16 - r(0.38), 1, () => {
    line(-62, 6, 62, -18, 12, D)
    line(0, -10, 103, -26, 8, D)
    line(0, -14, 101, -30, 2, L)
    line(87, -24, 105, -27, 11, D)
    poly(D, -42, 7, -5, -30, 23, -28, 14, 15, -29, 22)
    poly(M, -30, 9, -5, -28, 16, -26, 11, 9)
    line(-18, -18, 21, -24, 6, D)
    for (const i of [-8, 24]) {
      dot(i, 16, 18, D)
      ring(i, 16, 12, M, 4)
      dot(i, 16, 4, L)
    }
    glow(107, -27, 30, A)
    star(110, -27, 9, 3, 13, white)
  })
}
function plane(x, y, s, key, bomber) {
  at(x, y, -0.38 + r(0.45), s, () => {
    const jet = key == 'wwiii',
      b = jet ? 27 : 0
    poly(D, -79, -4, -83, -27, -71, -26, -45, -7, -2, -11, 24, -9, 59, -4, 76, 1, 42, 8, -55, 7, -80, 1)
    poly(M, -71, -3, -2, -10, 29, -8, 51, -3, 12, 2, -45, 2)
    poly(D, 0, -7, -30 - b, -47, -10 - b, -48, 23, -8)
    poly(D, -9, 0, -54 - b, 44, -22 - b, 46, 38, 1)
    poly(M, -7, 3, -46 - b, 40, -24 - b, 40, 23, 3)
    if (key == 'wwi') {
      line(-13, 0, -45, 36, 6, D)
      line(12, 2, -27, 38, 6, D)
      poly(D, -10, -20, -53, 18, -23, 24, 17, -18)
      line(-39, 30, -39, 16, 3, D)
      line(0, -3, 0, -21, 3, D)
    }
    if (!jet) {
      oval(60, 0, 3, 24, L + 'b5')
      box(52, -6, 9, 12, D)
    }
    if (bomber) {
      oval(-16, 22, 20, 5, D, -0.15)
      oval(1, -23, 17, 5, D)
    }
    oval(12, -8, 14, 7, D)
    oval(14, -10, 9, 3, L)
    box(-59, -5, 9, 10, A)
    line(-44 - b, 44, -24 - b, 46, 3, A)
  })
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
function plan(type, c) {
  const side = type == 'counter',
    science = type == 'science',
    x = 48 + r(102)
  for (let i = -8; i < 17; i++) {
    line(0, i * 18, 208, i * 18 - 42, 1, L + '45')
    line(i * 21, 0, i * 21 + 52, 156, 1, L + '45')
  }
  let u = 0,
    v = r(108) + 28
  for (let i = 0; i < 6; i++) {
    const a = u + 31 + r(23),
      b = r(120) + 17
    line(u, v, a, b, 3, D)
    line(u, v, a, b, 1.6, A)
    dot(u, v, 5, D)
    dot(u, v, 2.5, A)
    u = a
    v = b
  }
  const n = c.rule.cost + c.name.codePointAt(0)
  at(x * 0.4 + 62, 76, r(0.26) - 0.13, 1.15, () => {
    dot(0, 0, 45, D)
    ring(0, 0, 44, L, 1.5)
    for (let i = 0; i < 12; i++) ring(0, 0, 39, i % 3 === 0 ? A : M, 4, (i * pi) / 6 + 0.39, (i * pi) / 6)
    if (side) {
      poly(L, -23, -14, 0, -26, 23, -14, 21, 7, 0, 27, -21, 7)
      poly(M, -20, -12, 0, -22, 20, -12, 18, 5, 0, 23, -18, 5)
      poly(D, -18, 0, -6, -8, 6, -8, 18, 0, 6, 8, -6, 8)
      dot(0, 0, 6, A)
      dot(0, 0, 3, D)
    } else if (science) {
      for (let i = 0; i < 3; i++) {
        g.rotate(pi / 3)
        g.beginPath()
        g.ellipse(0, 0, 12, 30, 0, 0, tau)
        g.strokeStyle = white
        g.lineWidth = 2
        g.stroke()
      }
      dot(0, 0, 6, A)
    } else symbol(n, L, D, n % 4)
  })
}
function base(c) {
  const x = 100 + r(21)
  for (let i = -3; i <= 3; i++) {
    const h = 26 + r(29) + 27 * (i === 0)
    box(x + i * 20 - 10, 114 - h, 20, h, D)
    box(x + i * 20 - 10, 114 - h, 6, h, M)
    box(x + i * 20 - 12, 112 - h, 24, 3, D)
    for (let j = 10; j < h - 5; j += 8) box(x + i * 20 - 1, 114 - h + j, 6, 3, pick([A, L, M]))
  }
  box(x - 34, 94, 68, 29, D)
  box(x - 18, 99, 36, 21, M)
  poly(M, x - 23, 116, x + 22, 116, 190, 156, 25, 156)
  at(x, 78, 0, 0.59, () => symbol(c.name.charCodeAt(0), white, D, 0))
}
function cosmos(c) {
  const type = c.art
  terrain(125, true)
  if (type == 'headquarters') return base(c)
  if (['counter', 'order', 'science'].includes(type)) return plan(type, c)
  const n = c.rule.cost
  at(104, 76, -0.44 + r(0.54), 0.79 + r(0.28), () => {
    if (type == 'infantry') {
      ring(0, 0, 48, L, 1)
      ring(0, 0, 42, white, 2, 4.25, 1)
      const a = pick([3, 4, 5, 6])
      for (let i = 0; i < a; i++) {
        g.rotate(tau / a)
        poly(D, -20, -6, -30, -53, 3, -29, 8, -8)
        line(-28, -49, 1, -28, 2, L)
        dot(-17, -29, 3, A)
      }
      dot(0, 0, 24, D)
      symbol(n, L, D, n % 4)
    } else {
      const span = pick([28, 43, 51])
      for (const j of [-1, 1]) {
        line(-105, j * 18, -46, j * 18, 4, A)
        line(-120, j * 18, -55, j * 18, 1, white)
        poly(D, -49, 0, -74, j * span, -12, j * span * 0.7, 56, 0)
        poly(M, -40, 0, -63, j * (span - 4), -25, j * span * 0.6, 36, 0)
        line(-58, j * span * 0.86, -10, j * span * 0.6, 2, L)
        if (type == 'artillery' || type == 'bomber') {
          box(-13, j * 23, 87, 5, D)
          box(65, j * 23, 12, 2, A)
        }
        glow(-49, j * 18, 17, A)
      }
      poly(shade, -55, -14, 12, -18, 89, 0, 5, 18, -62, 13)
      poly(M, -47, -11, 12, -17, 87, 0, -22, 0)
      line(10, -16, 83, -1, 2, white)
      for (let i = -4; i < 5; i++) box(i * 8, -3, 5, 3, L)
      if (type == 'tank') {
        ring(-33, 0, 40, L, 5)
        ring(-33, 0, 34, D, 3)
      }
    }
  })
}
function vault(c) {
  const type = c.art
  box(0, 0, W, H, gradient(D, M))
  box(15, 14, 178, 120, D)
  for (let i = 0; i < 4; i++) {
    const t = i * 8
    box(15 + t, 14 + t, 3, 117 - 2 * t, M)
    box(190 - t, 14 + t, 3, 117 - 2 * t, M)
    box(15 + t, 14 + t, 175 - 2 * t, 2, M)
    line(0, 155 - i * 7, 92, 93 - i * 6, 2, M)
    line(208, 155 - i * 7, 116, 93 - i * 6, 2, M)
  }
  box(53, 42, 102, 75, gradient(M, D, 42, 115))
  box(182, 47, 4, 20, A)
  box(23, 47, 4, 20, A)
  box(62, 18, 84, 3, L)
  poly(L + '24', 63, 22, 145, 22, 191, 129, 17, 129)
  glow(104, 75, 71, L)
  if (type == 'mtf') {
    troop(47, 95, 0.55, true, true)
    troop(165, 100, 0.62, true, true)
    troop(94, 94, 1.25, true)
    return
  }
  oval(104, 128, 46, 7, D)
  oval(104, 124, 40, 3, L)
  const n = Number(c.rule.id.split('.')[1])
  at(104, 76, -0.4 + r(0.8), 0.87 + r(0.27), () => {
    if (type == 'space') {
      for (let i = 0; i < 4; i++) {
        g.rotate(0.32)
        g.strokeStyle = i % 2 ? D : white
        g.lineWidth = 4
        g.strokeRect(-32, -32, 64, 64)
        g.scale(0.77, 0.77)
      }
      dot(0, 0, 34, D)
      dot(0, 0, 18, A)
    } else if (type == 'machine' || type == 'gear') {
      star(0, 0, 9, 29, 42, D)
      star(0, 0, 9, 23, 33, M)
      dot(0, 0, 22, D)
      at(0, 0, 0, 0.73, () => symbol(n, L, D, n % 4))
    } else if (type == 'time') {
      dot(0, 0, 38, D)
      ring(0, 0, 33, white, 2)
      for (let i = 0; i < 12; i++) {
        g.rotate(pi / 6)
        line(0, -31, 0, -25, 2, L)
      }
      line(0, 0, 0, -23, 2, A)
      g.rotate(r(tau))
      line(0, 0, 0, -18, 4, white)
      dot(0, 0, 4, L)
    } else if (type == 'record') {
      box(-31, -36, 60, 76, D)
      box(-26, -33, 52, 68, M)
      box(-24, -36, 54, 68, white)
      for (let i = 0; i < 7; i++) box(-14, -26 + i * 8, 12 + r(23), pick([1, 3, 5]), i % 3 ? D : M)
      at(14, 17, 0, 0.58, () => symbol(n, D, A, n % 4))
    } else if (type == 'mind') {
      poly(D, -52, 0, -23, -21, 4, -26, 34, -15, 52, 0, 20, 20, -19, 20)
      oval(0, -1, 34, 16, white)
      dot(0, -1, 16, M)
      dot(0, -1, 11, D)
      dot(4, -6, 4, L)
    } else {
      const a = pick([3, 4, 5, 7])
      for (let i = 0; i < a; i++) {
        g.rotate(tau / a)
        const j = 22 + r(25)
        poly(D, -12, -8, 0, -j, 14, -11, 0, 12)
        poly(M, 0, -j, 12, -10, 1, 3)
        dot(4, -j, 3, A)
      }
      dot(0, 0, 17, D)
      star(0, 0, a, 5, 13, L)
    }
  })
  for (let i = 0; i < 14; i++) dot(46 + r(116), 34 + r(85), 0.4 + r(1.4), white)
}

// Pixel-cut wildlife, drawn from simple blocks and planes. No game textures.
function wild(c) {
  const t = c.art,
    a = c.name.split('·')[0]
  const sites = {
    主世界: [3, 4, 10],
    下界: [5, 9],
    末地: [7, 11],
    暮色森林: [6, 7, 10],
    冰火群岛: [4, 5, 8],
    水产养殖: [6, 8],
    荒野: [2, 3, 10],
  }
  colors(pick(sites[c.group]))
  terrain(101, c.group == '末地')
  for (let i = 0; i < 10; i++) {
    const x = r() < 0.5 ? r(49) : 159 + r(49),
      h = r(82)
    box(x, 118 - h, 9, 75, D)
    box(x, 118 - h, 3, 55, M)
    if (t != '水') {
      box(x - 15, 106 - h, 34, 14, M)
      box(x - 9, 100 - h, 26, 11, D)
    }
    box(x - 9, 122 + r(18), 22, 7, M)
  }
  if (t == '水') {
    for (let i = 0; i < 14; i++) ring(r(206), r(145), r(6), L, 1)
  }
  const step = Number(c.rule.id.split('.').at(-1))
  at(101, 82, t == '水' || t == '翼' ? r(0.6) - 0.35 : 0, 0.75 + 0.08 * step, () => {
    const ink = pick([M, D, '#73503a', '#b56842', '#4c7188', '#585777', '#a0aebb'])
    function brick(x, y, w, h, col = ink) {
      box(x - 2, y - 2, w + 4, h + 4, shade)
      box(x, y, w, h, col)
      box(x, y, w, Math.min(h, 4), white + '87')
      box(x, y, 6, h, shade + '55')
      box(x, y + h - 4, w, 4, shade + '75')
    }
    if (t == '水') {
      const tall = a.includes('豚') || a.includes('龟') || a.includes('鲽')
      brick(-60, -18, 19, 36)
      brick(-45, -8, 15, 16)
      brick(-13, -26, 19, 16, A)
      brick(-32, tall ? -30 : -17, 66, tall ? 60 : 34)
      brick(26, -13, 24, 27)
      brick(-16, 3, 19, 10, A)
      box(37, -5, 7, 7, D)
      box(40, -5, 3, 3, white)
    } else if (t == '兽' || t == '甲') {
      const rabbit = /兔|驴|骆驼|羊驼|马/.test(a),
        horn = /鹿|羊|牛/.test(a),
        flat = /熊|猪|牛|兽/.test(a)
      brick(-52, -17, 14, 20)
      brick(-62, -26, 13, 16)
      for (const x of [-27, -13, 13, 27]) brick(x - 6, 11, 12, x % 3 == 0 ? 30 : 25, D)
      brick(-40, flat ? -21 : -11, 73, flat ? 46 : 32)
      const y = rabbit ? -40 : -30
      brick(14, y, 34, 36)
      brick(38, y + 19, 21, 15, white)
      for (const x of [16, 36]) {
        brick(x, y - (rabbit ? 28 : 10), 10, rabbit ? 27 : 10, horn ? L : ink)
        if (horn) brick(x + 4, y - 22, 6, 17, L)
      }
      if (t == '甲') for (let i = 0; i < 3; i++) brick(-42 + i * 17, -26, 15, 32, M)
      box(36, y + 10, 7, 8, shade)
      box(38, y + 10, 3, 3, white)
      box(52, y + 20, 7, 5, shade)
    } else if (['龙', '翼', '虫'].includes(t) || a == '火龙') {
      for (const x of [-1, 1]) {
        g.save()
        g.scale(x, 1)
        for (let i = 0; i < 4; i++) brick(13 + i * 12, -17 - i * 9, 14, 42 - i * 6, i % 2 ? ink : M)
        if (t == '虫')
          for (let i = 0; i < 3; i++) {
            brick(14 + 9 * i, 3 - 6 * i, 10, 21)
            brick(17 + 9 * i, 18 - 6 * i, 14, 7)
          }
        g.restore()
      }
      brick(-14, -18, 28, 45)
      brick(-19, -29, 38, 30)
      for (const x of [-13, 6]) box(x, -17, 7, 8, L)
      brick(-7, -7, 14, 10, A)
      if (t == '龙' || a == '火龙') {
        brick(-12, 25, 29, 16)
        brick(14, 34, 35, 10)
        brick(44, 24, 10, 17)
      }
    } else {
      for (let i = 0; i < 9; i++) brick(r(90) - 49, r(58) - 30, 8, 14, i % 2 ? M : A)
      brick(-17, -9, 34, 39)
      brick(-23, -40, 46, 35)
      for (let i = -1; i <= 1; i += 2) {
        box(i * 11 - 4, -25, 9, 8, A)
        brick(i * 26 - 6, -1, 12, 29, D)
      }
      brick(-8, 4, 16, 13, L)
    }
  })
}
function draw(c, key) {
  reset(c.rule.id)
  colors(
    key == 'three'
      ? pick([6, 7, 8, 9, 10, 11])
      : key == 'scp'
        ? pick([0, 1, 5, 6, 7, 8, 9, 10, 11])
        : Math.floor(r(6)),
  )
  if (key == 'mc') wild(c)
  else if (key == 'scp') vault(c)
  else if (key == 'three') cosmos(c)
  else {
    const type = c.art,
      air = ['fighter', 'bomber'].includes(type)
    field(key, air)
    if (air) {
      const bomber = type == 'bomber'
      plane(51, 46, 0.34, key, bomber)
      plane(160, 113, 0.27, key, bomber)
      plane(110, 74, 0.91 + r(0.2), key, bomber)
    } else if (type == 'infantry') {
      for (let i = 0; i < 3; i++) troop(i * 74 + 31, 92 + r(10), 0.38 + r(0.27), key == 'wwiii', true)
      troop(67 + r(54), 92 + r(9), 1.12 + r(0.17), key == 'wwiii')
    } else if (type == 'tank') vehicle(key)
    else if (type == 'artillery') gun()
    else if (type == 'headquarters') base(c)
    else plan(type, c)
  }
  box(0, 104, W, 52, gradient(shade + '00', shade + 'a0', 104, H))
  const shadow = g.createRadialGradient(104, 78, 57, 104, 78, 137)
  shadow.addColorStop(0, shade + '00')
  shadow.addColorStop(1, shade + '77')
  box(0, 0, W, H, shadow)
}
function render(key) {
  const p = JSON.parse(fs.readFileSync(root + key + '.json', 'utf8'))
  for (const [i, f] of p.factions.entries()) {
    const icon = createCanvas(128, 128)
    g = icon.getContext('2d')
    at(64, 64, 0, 1.95, () => symbol(i, white, '#192633', i % 4))
    fs.writeFileSync(root + f.id + '.png', icon.toBuffer('image/png'))
    p.cards.push({ name: f.title, art: 'headquarters', rule: { id: f.hq } })
  }
  const canvas = createCanvas(W * 8, H * 8)
  g = canvas.getContext('2d')
  let total = 0
  for (let start = 0; start < p.cards.length; start += 64) {
    box(0, 0, W * 8, H * 8, shade)
    for (let j = 0; j < 64 && start + j < p.cards.length; j++) {
      g.save()
      g.translate((j % 8) * W, Math.floor(j / 8) * H)
      g.beginPath()
      g.rect(0, 0, W, H)
      g.clip()
      draw(p.cards[start + j], key)
      g.restore()
    }
    const buf = canvas.encodeSync('webp', 73)
    fs.writeFileSync(root + key + '-v' + String(start / 64).padStart(3, '0') + '.webp', buf)
    total += buf.length
  }
  console.log(key, p.cards.length, total)
}
const input = process.argv.slice(2)
for (const key of input.length ? input : ['scp', 'mc', 'wwii', 'wwi', 'wwiii', 'three']) render(key)
