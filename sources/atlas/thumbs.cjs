// The standalone index also works offline, without unpacking any art in the browser.
const { createCanvas, loadImage } = require('@napi-rs/canvas')
const fs = require('node:fs')
const base = 'draft/collection/'
async function make() {
  const sheets = JSON.parse(fs.readFileSync(base + 'plates.json', 'utf8'))
  const result = {}
  for (const [name, cols, rows] of sheets) {
    const image = await loadImage(fs.readFileSync(base + 'plates/' + name))
    const canvas = createCanvas(144 * cols, 108 * rows)
    const ctx = canvas.getContext('2d')
    ctx.imageSmoothingQuality = 'high'
    ctx.drawImage(image, 0, 0, canvas.width, canvas.height)
    result[name] = [cols, rows, canvas.encodeSync('webp', 68).toString('base64')]
  }
  fs.writeFileSync(base + 'thumbs.json', JSON.stringify(result))
}
make().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
