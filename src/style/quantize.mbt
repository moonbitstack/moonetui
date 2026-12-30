// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Terminal colour capability tier for automatic graceful degradation.
#derive(Eq, Debug)
pub(all) enum ColorDepth {
  TrueColor
  Ansi256
  Ansi16
  NoColor
}

///|
pub extend ColorDepth with Debug::{to_repr}

///|
pub extend ColorDepth with Eq::{equal, not_equal}

///|
/// Convert a `@moonrgba.Color` into perceptual Oklch Cartesian `(L, a, b)`.
fn oklch_coords(color : @moonrgba.Color) -> (Double, Double, Double) {
  let (l, c, h) = color.to_oklch().components()
  if h.is_nan() || c <= 0.0 {
    return (l, 0.0, 0.0)
  }
  let rad = h * @math.PI / 180.0
  (l, c * @math.cos(rad), c * @math.sin(rad))
}

///|
/// Squared perceptual distance between two Oklch Cartesian coordinates.
fn oklch_dist2(
  first : (Double, Double, Double),
  second : (Double, Double, Double),
) -> Double {
  let dl = first.0 - second.0
  let da = first.1 - second.1
  let db = first.2 - second.2
  dl * dl + da * da + db * db
}

///|
let ansi256_oklch : Array[(Double, Double, Double)] = {
  let out : Array[(Double, Double, Double)] = []
  for code in 0..<256 {
    out.push(oklch_coords(@moonrgba.Ansi256::of(code).color()))
  }
  out
}

///|
let ansi16_oklch : Array[(Double, Double, Double)] = {
  let out : Array[(Double, Double, Double)] = []
  for code in 0..<16 {
    match @moonrgba.Ansi16::of(code) {
      Some(named) => out.push(oklch_coords(named.color()))
      None => out.push((0.0, 0.0, 0.0))
    }
  }
  out
}

///|
/// Nearest xterm 256-colour index (16..=255 cube + grey ramp) by Oklch distance.
fn nearest_ansi256_oklch(color : @moonrgba.Color) -> Int32 {
  let target = oklch_coords(color)
  let mut best : Int32 = 16
  let mut best_dist = oklch_dist2(target, ansi256_oklch[16])
  for code in 17..<256 {
    let d = oklch_dist2(target, ansi256_oklch[code])
    if d < best_dist {
      best = code
      best_dist = d
    }
  }
  best
}

///|
/// Nearest ANSI 16-colour index (0..=15) by Oklch distance.
fn nearest_ansi16_oklch(color : @moonrgba.Color) -> Int32 {
  let target = oklch_coords(color)
  let mut best : Int32 = 0
  let mut best_dist = oklch_dist2(target, ansi16_oklch[0])
  for code in 1..<16 {
    let d = oklch_dist2(target, ansi16_oklch[code])
    if d < best_dist {
      best = code
      best_dist = d
    }
  }
  best
}

///|
/// Quantize a `@moonrgba.Color` to the requested terminal colour capability tier
/// using Oklch perceptual distance.
pub fn quantize_color(color : @moonrgba.Color, depth : ColorDepth) -> Colour {
  if color.is_current() {
    return Default
  }
  match depth {
    TrueColor => Colour::from_rgba(color)
    Ansi256 => Ansi256(nearest_ansi256_oklch(color))
    Ansi16 => Ansi(nearest_ansi16_oklch(color))
    NoColor => Default
  }
}

///|
/// Quantize a `Colour` down to the requested terminal colour capability tier.
pub fn Colour::quantize(self : Colour, depth : ColorDepth) -> Colour {
  match depth {
    TrueColor => self
    Ansi256 =>
      match self {
        Default | Ansi(_) | Ansi256(_) => self
        Rgb(r, g, b) => quantize_color(@moonrgba.Color::rgb(r, g, b), Ansi256)
      }
    Ansi16 =>
      match self {
        Default | Ansi(_) => self
        Ansi256(i) => quantize_color(@moonrgba.Ansi256::of(i).color(), Ansi16)
        Rgb(r, g, b) => quantize_color(@moonrgba.Color::rgb(r, g, b), Ansi16)
      }
    NoColor => Default
  }
}

///|
/// Quantize foreground and background colours of a `Style` to `depth`.
pub fn Style::quantize(self : Style, depth : ColorDepth) -> Style {
  {
    fg: self.fg.quantize(depth),
    bg: self.bg.quantize(depth),
    attrs: self.attrs,
  }
}

///|
/// Wrap `text` in an OSC 8 clickable terminal hyperlink escape sequence.
pub fn osc8_link(url : String, text : String) -> String {
  if url.is_empty() {
    return text
  }
  "\u{1b}]8;;\{url}\u{1b}\\\{text}\u{1b}]8;;\u{1b}\\"
}
