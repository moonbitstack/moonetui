// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Terminal pixel output protocol with automatic sub-cell fallbacks.
#derive(Eq, Debug)
pub(all) enum PixelProto {
  Kitty
  Sixel
  Sextant
  HalfBlock
  Braille
}

///|
pub extend PixelProto with Debug::{to_repr}

///|
pub extend PixelProto with Eq::{equal, not_equal}

///|
/// Packed RGBA8 image raster suitable for terminal graphics emission.
#derive(Eq, Debug)
pub(all) struct PixelImage {
  width : Int32
  height : Int32
  data : Array[Byte]
}

///|
pub extend PixelImage with Debug::{to_repr}

///|
pub extend PixelImage with Eq::{equal, not_equal}

///|
pub fn PixelImage::new(
  width : Int32,
  height : Int32,
  data : Array[Byte],
) -> PixelImage {
  let w = if width < 0 { 0 } else { width }
  let h = if height < 0 { 0 } else { height }
  { width: w, height: h, data, }
}

///|
/// Construct a `PixelImage` from row-major `@moonrgba.Color` pixels.
pub fn PixelImage::from_rgba(
  width : Int32,
  height : Int32,
  pixels : Array[@moonrgba.Color],
) -> PixelImage {
  let w = if width < 0 { 0 } else { width }
  let h = if height < 0 { 0 } else { height }
  let data : Array[Byte] = []
  let total = w * h
  for i in 0..<total {
    if i < pixels.length() {
      let (r, g, b) = pixels[i].rgb8()
      data.push(r.to_byte())
      data.push(g.to_byte())
      data.push(b.to_byte())
      data.push((255).to_byte())
    } else {
      data.push((0).to_byte())
      data.push((0).to_byte())
      data.push((0).to_byte())
      data.push((0).to_byte())
    }
  }
  { width: w, height: h, data, }
}

///|
/// Sample RGBA channels at `(x, y)`, returning `(0, 0, 0, 0)` out of bounds.
pub fn PixelImage::at(
  self : PixelImage,
  x : Int32,
  y : Int32,
) -> (Int32, Int32, Int32, Int32) {
  if x < 0 || y < 0 || x >= self.width || y >= self.height {
    return (0, 0, 0, 0)
  }
  let idx = (y * self.width + x) * 4
  if idx + 3 >= self.data.length() {
    return (0, 0, 0, 0)
  }
  (
    self.data[idx].to_int(),
    self.data[idx + 1].to_int(),
    self.data[idx + 2].to_int(),
    self.data[idx + 3].to_int(),
  )
}

///|
fn PixelImage::sample(
  self : PixelImage,
  sx : Int32,
  sy : Int32,
  sw : Int32,
  sh : Int32,
) -> (Int32, Int32, Int32, Int32) {
  if self.width <= 0 || self.height <= 0 || sw <= 0 || sh <= 0 {
    return (0, 0, 0, 0)
  }
  let px = sx * self.width / sw
  let py = sy * self.height / sh
  self.at(px, py)
}

///|
let b64_chars : String = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

///|
fn base64_encode(bytes : Array[Byte]) -> String {
  let out = StringBuilder()
  let n = bytes.length()
  let mut i = 0
  while i < n {
    let b0 = bytes[i].to_int()
    let b1 = if i + 1 < n { bytes[i + 1].to_int() } else { 0 }
    let b2 = if i + 2 < n { bytes[i + 2].to_int() } else { 0 }
    let triple = (b0 << 16) | (b1 << 8) | b2
    out.write_char(b64_chars[(triple >> 18) & 63].to_int().unsafe_to_char())
    out.write_char(b64_chars[(triple >> 12) & 63].to_int().unsafe_to_char())
    if i + 1 < n {
      out.write_char(b64_chars[(triple >> 6) & 63].to_int().unsafe_to_char())
    } else {
      out.write_char('=')
    }
    if i + 2 < n {
      out.write_char(b64_chars[triple & 63].to_int().unsafe_to_char())
    } else {
      out.write_char('=')
    }
    i = i + 3
  }
  out.to_string()
}

///|
/// Encode `img` using the Kitty Graphics Protocol with 4096-byte base64 chunks.
pub fn encode_kitty(
  img : PixelImage,
  cols : Int32,
  rows : Int32,
  id~ : Int32 = 1,
) -> String {
  if img.width <= 0 || img.height <= 0 || cols <= 0 || rows <= 0 {
    return ""
  }
  let payload = base64_encode(img.data)
  let total = payload.length()
  let chunk_size = 4096
  let out = StringBuilder()
  let mut offset = 0
  while offset < total || total == 0 {
    let end = if offset + chunk_size < total {
      offset + chunk_size
    } else {
      total
    }
    let more = if end < total { 1 } else { 0 }
    if offset == 0 {
      out.write_string(
        "\u{1b}_Ga=T,f=32,s=\{img.width},v=\{img.height},c=\{cols},r=\{rows},i=\{id},m=\{more};",
      )
    } else {
      out.write_string("\u{1b}_Gm=\{more};")
    }
    if end > offset {
      out.write_string(payload[offset:end].to_owned())
    }
    out.write_string("\u{1b}\\")
    offset = end
    if total == 0 {
      break
    }
  }
  out.to_string()
}

///|
/// Encode `img` as a DEC Sixel DCS stream with a quantized RGB palette.
pub fn encode_sixel(img : PixelImage, max_colors~ : Int32 = 16) -> String {
  if img.width <= 0 || img.height <= 0 {
    return ""
  }
  let limit = if max_colors < 2 {
    2
  } else if max_colors > 256 {
    256
  } else {
    max_colors
  }
  let palette : Array[(Int32, Int32, Int32)] = []
  let indices : Array[Int32] = []
  for y in 0..<img.height {
    for x in 0..<img.width {
      let (r, g, b, a) = img.at(x, y)
      if a < 128 {
        indices.push(-1)
        continue
      }
      // Quantize to 6-bit coarse buckets to stay compact inside `limit`.
      let qr = r / 32 * 32
      let qg = g / 32 * 32
      let qb = b / 32 * 32
      let mut found = -1
      for p in 0..<palette.length() {
        if palette[p] == (qr, qg, qb) {
          found = p
          break
        }
      }
      if found < 0 && palette.length() < limit {
        found = palette.length()
        palette.push((qr, qg, qb))
      }
      if found < 0 {
        // Nearest colour in existing palette.
        let mut best = 0
        let mut best_d = 1000000000
        for p in 0..<palette.length() {
          let (pr, pg, pb) = palette[p]
          let dr = r - pr
          let dg = g - pg
          let db = b - pb
          let d = dr * dr + dg * dg + db * db
          if d < best_d {
            best_d = d
            best = p
          }
        }
        found = best
      }
      indices.push(found)
    }
  }
  let out = StringBuilder()
  out.write_string("\u{1b}Pq")
  for p in 0..<palette.length() {
    let (r, g, b) = palette[p]
    let pr = r * 100 / 255
    let pg = g * 100 / 255
    let pb = b * 100 / 255
    out.write_string("#\{p};2;\{pr};\{pg};\{pb}")
  }
  let mut band_y = 0
  while band_y < img.height {
    for p in 0..<palette.length() {
      let mut any = false
      let row_buf = StringBuilder()
      for x in 0..<img.width {
        let mut bits = 0
        for dy in 0..<6 {
          let y = band_y + dy
          if y < img.height && indices[y * img.width + x] == p {
            bits = bits | (1 << dy)
          }
        }
        if bits != 0 {
          any = true
        }
        row_buf.write_char((63 + bits).unsafe_to_char())
      }
      if any {
        out.write_string("#\{p}")
        out.write_string(row_buf.to_string())
        out.write_char('$')
      }
    }
    band_y = band_y + 6
    if band_y < img.height {
      out.write_char('-')
    }
  }
  out.write_string("\u{1b}\\")
  out.to_string()
}

///|
fn sextant_char(mask : Int32) -> Char {
  match mask {
    0 => ' '
    21 => '\u{258c}'
    42 => '\u{2590}'
    63 => '\u{2588}'
    m => {
      let adj = if m > 42 { m - 3 } else if m > 21 { m - 2 } else { m - 1 }
      (0x1FB00 + adj).unsafe_to_char()
    }
  }
}

///|
/// Render `img` as Unicode 13 2x3 sextant block strips bounded to `(cols, rows)`.
pub fn render_sextant(
  img : PixelImage,
  cols : Int32,
  rows : Int32,
) -> Array[@strip.Strip] {
  if cols <= 0 || rows <= 0 {
    return []
  }
  let sw = cols * 2
  let sh = rows * 3
  let out : Array[@strip.Strip] = []
  for r in 0..<rows {
    let segs : Array[@strip.Strip] = []
    for c in 0..<cols {
      let samples : Array[(Int32, Int32, Int32, Int32)] = []
      let mut sum_l = 0
      let mut count = 0
      for dy in 0..<3 {
        for dx in 0..<2 {
          let p = img.sample(c * 2 + dx, r * 3 + dy, sw, sh)
          samples.push(p)
          if p.3 >= 128 {
            sum_l = sum_l + p.0 * 299 + p.1 * 587 + p.2 * 114
            count = count + 1
          }
        }
      }
      if count == 0 {
        segs.push(@strip.Strip::of(" ", @style.default))
        continue
      }
      let thresh = sum_l / count
      let mut mask = 0
      let mut fg_r = 0
      let mut fg_g = 0
      let mut fg_b = 0
      let mut fg_n = 0
      let mut bg_r = 0
      let mut bg_g = 0
      let mut bg_b = 0
      let mut bg_n = 0
      for i in 0..<6 {
        let p = samples[i]
        let lum = p.0 * 299 + p.1 * 587 + p.2 * 114
        if p.3 >= 128 && lum >= thresh {
          mask = mask | (1 << i)
          fg_r = fg_r + p.0
          fg_g = fg_g + p.1
          fg_b = fg_b + p.2
          fg_n = fg_n + 1
        } else {
          bg_r = bg_r + p.0
          bg_g = bg_g + p.1
          bg_b = bg_b + p.2
          bg_n = bg_n + 1
        }
      }
      let fg = if fg_n > 0 {
        @style.Colour::rgb(fg_r / fg_n, fg_g / fg_n, fg_b / fg_n)
      } else {
        @style.Colour::Default
      }
      let bg = if bg_n > 0 {
        @style.Colour::rgb(bg_r / bg_n, bg_g / bg_n, bg_b / bg_n)
      } else {
        @style.Colour::Default
      }
      segs.push(
        @strip.Strip::of(
          sextant_char(mask).to_string(),
          @style.Style::new(fg~, bg~),
        ),
      )
    }
    out.push(@strip.Strip::join(segs))
  }
  out
}

///|
/// Render `img` as 1x2 upper-half-block (`▀`) truecolor strips.
pub fn render_halfblock(
  img : PixelImage,
  cols : Int32,
  rows : Int32,
) -> Array[@strip.Strip] {
  if cols <= 0 || rows <= 0 {
    return []
  }
  let sh = rows * 2
  let out : Array[@strip.Strip] = []
  for r in 0..<rows {
    let segs : Array[@strip.Strip] = []
    for c in 0..<cols {
      let top = img.sample(c, r * 2, cols, sh)
      let bot = img.sample(c, r * 2 + 1, cols, sh)
      let fg = if top.3 >= 128 {
        @style.Colour::rgb(top.0, top.1, top.2)
      } else {
        @style.Colour::Default
      }
      let bg = if bot.3 >= 128 {
        @style.Colour::rgb(bot.0, bot.1, bot.2)
      } else {
        @style.Colour::Default
      }
      segs.push(@strip.Strip::of("▀", @style.Style::new(fg~, bg~)))
    }
    out.push(@strip.Strip::join(segs))
  }
  out
}

///|
/// Dispatch `img` rendering according to the selected terminal protocol.
pub fn render_pixel(
  img : PixelImage,
  cols : Int32,
  rows : Int32,
  proto : PixelProto,
) -> String {
  match proto {
    Kitty => encode_kitty(img, cols, rows)
    Sixel => encode_sixel(img)
    Sextant =>
      @comp.encode(@comp.full(render_sextant(img, cols, rows)), @style.default)
    HalfBlock | Braille =>
      @comp.encode(
        @comp.full(render_halfblock(img, cols, rows)),
        @style.default,
      )
  }
}
