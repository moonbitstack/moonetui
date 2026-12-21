// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
pub(all) enum Colour {
  Default
  Ansi(Int32)
  Ansi256(Int32)
  Rgb(Int32, Int32, Int32)
}

///|
pub let black : Colour = Ansi(0)

///|
pub let red : Colour = Ansi(1)

///|
pub let green : Colour = Ansi(2)

///|
pub let yellow : Colour = Ansi(3)

///|
pub let blue : Colour = Ansi(4)

///|
pub let magenta : Colour = Ansi(5)

///|
pub let cyan : Colour = Ansi(6)

///|
pub let white : Colour = Ansi(7)

///|
pub let bright_black : Colour = Ansi(8)

///|
pub let bright_red : Colour = Ansi(9)

///|
pub let bright_green : Colour = Ansi(10)

///|
pub let bright_yellow : Colour = Ansi(11)

///|
pub let bright_blue : Colour = Ansi(12)

///|
pub let bright_magenta : Colour = Ansi(13)

///|
pub let bright_cyan : Colour = Ansi(14)

///|
pub let bright_white : Colour = Ansi(15)

///|
pub fn Colour::rgb(r : Int32, g : Int32, b : Int32) -> Colour {
  Rgb(channel(r), channel(g), channel(b))
}

///|
#derive(Eq, Debug)
pub(all) suberror Refused {
  BadColour(text~ : String)
}

///|
pub fn Colour::parse(text : String) -> Colour raise Refused {
  if text.length() == 0 || text[0] != '#' {
    raise BadColour(text~)
  }
  match text.length() {
    4 => {
      let r = hex(text[1])
      let g = hex(text[2])
      let b = hex(text[3])
      if r < 0 || g < 0 || b < 0 {
        raise BadColour(text~)
      } else {
        Rgb(r * 17, g * 17, b * 17)
      }
    }
    7 => {
      let r = hex2(text[1], text[2])
      let g = hex2(text[3], text[4])
      let b = hex2(text[5], text[6])
      if r < 0 || g < 0 || b < 0 {
        raise BadColour(text~)
      } else {
        Rgb(r, g, b)
      }
    }
    _ => raise BadColour(text~)
  }
}

///|
pub fn Colour::to_rgb(self : Colour) -> (Int32, Int32, Int32)? {
  match self {
    Default => None
    Ansi(i) => @moonrgba.Ansi16::of(i).map(named => named.color().rgb8())
    Ansi256(i) => Some(@moonrgba.Ansi256::of(i).color().rgb8())
    Rgb(r, g, b) => Some((r, g, b))
  }
}

///|
pub fn Colour::to_ansi256(self : Colour) -> Colour {
  match self {
    Default => Default
    Ansi(_) => self
    Ansi256(_) => self
    Rgb(r, g, b) => Ansi256(@moonrgba.Color::rgb(r, g, b).to_ansi256().code())
  }
}

///|
pub fn Colour::to_ansi16(self : Colour) -> Colour {
  match self {
    Default => Default
    Ansi(_) => self
    Ansi256(i) => Ansi(@moonrgba.Ansi256::of(i).color().to_ansi16().code())
    Rgb(r, g, b) => Ansi(@moonrgba.Color::rgb(r, g, b).to_ansi16().code())
  }
}

///|
pub fn Colour::blend(self : Colour, other : Colour, factor : Int32) -> Colour {
  let f = clamp(factor, 0, 100)
  match (self.to_rgb(), other.to_rgb()) {
    (Some((r1, g1, b1)), Some((r2, g2, b2))) =>
      Rgb(mix(r1, r2, f), mix(g1, g2, f), mix(b1, b2, f))
    (None, _) => if f >= 50 { other } else { self }
    (_, None) => if f >= 50 { other } else { self }
  }
}

///|
fn mix(a : Int32, b : Int32, factor : Int32) -> Int32 {
  a + (b - a) * factor / 100
}

///|
fn channel(value : Int32) -> Int32 {
  clamp(value, 0, 255)
}

///|
fn clamp(value : Int32, low : Int32, high : Int32) -> Int32 {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
fn hex(unit : UInt16) -> Int32 {
  let code = unit.to_int()
  if code >= 48 && code <= 57 {
    code - 48
  } else if code >= 97 && code <= 102 {
    code - 87
  } else if code >= 65 && code <= 70 {
    code - 55
  } else {
    -1
  }
}

///|
fn hex2(hi : UInt16, lo : UInt16) -> Int32 {
  let h = hex(hi)
  let l = hex(lo)
  if h < 0 || l < 0 {
    -1
  } else {
    h * 16 + l
  }
}

///|
pub extend Colour with Debug::{to_repr}

///|
pub extend Colour with Eq::{not_equal, equal}

///|
pub extend Refused with Eq::{equal, not_equal}

///|
pub extend Refused with Debug::{to_repr}
