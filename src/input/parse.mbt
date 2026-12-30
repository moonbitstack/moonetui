// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
const MAX_SEQ : Int32 = 32

///|
let alt : @event.Mods = { ctrl: false, alt: true, shift: false, }

///|
pub struct Parser {
  mut buf : Array[Int32]
  mut head : Int32
  mut pasting : Bool
  pasted : StringBuilder
}

///|
pub fn Parser::new() -> Parser {
  { buf: [], head: 0, pasting: false, pasted: StringBuilder(), }
}

///|
pub fn Parser::reset(self : Parser) -> Unit {
  self.buf = []
  self.head = 0
  self.pasting = false
  self.pasted.reset()
}

///|
pub fn Parser::pending(self : Parser) -> Int32 {
  self.buf.length() - self.head
}

///|
pub fn Parser::feed(
  self : Parser,
  data : Bytes,
  out : Array[@event.Event],
) -> Unit {
  for i in 0..<data.length() {
    self.buf.push(data[i].to_int())
  }
  self.drain(out)
}

///|
pub fn Parser::idle(self : Parser, out : Array[@event.Event]) -> Unit {
  if self.pending() == 1 && self.at(0) == 0x1B {
    out.push(Key(@event.Key::of(Escape)))
    self.consume(1)
  }
  // Input stopped inside a multi-byte character: it will not be finished.
  while !self.pasting && self.pending() > 0 && self.at(0) >= 0x80 {
    out.push(Key(@event.Key::of(Char(0xFFFD))))
    self.consume(1)
    self.drain(out)
  }
}

///|
fn Parser::drain(self : Parser, out : Array[@event.Event]) -> Unit {
  while self.pending() > 0 {
    let used = self.step(out)
    if used == 0 {
      break
    }
    self.consume(used)
  }
  self.compact()
}

///|
fn Parser::step(self : Parser, out : Array[@event.Event]) -> Int32 {
  if self.pasting {
    return self.step_paste(out)
  }
  let first = self.at(0)
  if first != 0x1B {
    return self.step_text(first, out)
  }
  if self.pending() < 2 {
    return 0
  }
  match self.at(1) {
    0x5B => self.step_csi(out)
    0x4F => self.step_ss3(out)
    0x1B => {
      out.push(Key(@event.Key::with_mods(Escape, alt)))
      2
    }
    next if next < 0x20 || next == 0x7F => {
      let key = control_key(next)
      out.push(Key({ ..key, mods: { ..key.mods, alt: true, }, }))
      2
    }
    _ =>
      match decode(self.buf, self.head + 1, self.buf.length()) {
        Some((code, size)) => {
          out.push(Key(@event.Key::with_mods(Char(code), alt)))
          1 + size
        }
        None => 0
      }
  }
}

///|
fn Parser::step_text(
  self : Parser,
  first : Int32,
  out : Array[@event.Event],
) -> Int32 {
  if first < 0x20 || first == 0x7F {
    out.push(Key(control_key(first)))
    return 1
  }
  match decode(self.buf, self.head, self.buf.length()) {
    Some((code, size)) => {
      out.push(Key(@event.Key::char(code)))
      size
    }
    None => 0
  }
}

///|
fn Parser::step_paste(self : Parser, out : Array[@event.Event]) -> Int32 {
  let close = [0x1B, 0x5B, 0x32, 0x30, 0x31, 0x7E]
  let mut i = 0
  while i < self.pending() {
    if self.starts_with(i, close) {
      out.push(Paste(self.pasted.to_string()))
      self.pasted.reset()
      self.pasting = false
      return i + close.length()
    }
    if self.prefix_of(i, close) {
      break
    }
    match decode(self.buf, self.head + i, self.buf.length()) {
      Some((code, size)) => {
        write_code(self.pasted, code)
        i = i + size
      }
      None => break
    }
  }
  if i == 0 {
    0
  } else {
    i
  }
}

///|
fn Parser::step_ss3(self : Parser, out : Array[@event.Event]) -> Int32 {
  if self.pending() < 3 {
    return 0
  }
  let code : @event.KeyCode? = match self.at(2) {
    0x41 => Some(Up)
    0x42 => Some(Down)
    0x43 => Some(Right)
    0x44 => Some(Left)
    0x48 => Some(Home)
    0x46 => Some(End)
    0x4D => Some(Enter)
    0x50 => Some(F(1))
    0x51 => Some(F(2))
    0x52 => Some(F(3))
    0x53 => Some(F(4))
    // A keypad whose function keys are letters rather than numbers.
    0x74 => Some(F(5))
    0x75 => Some(F(6))
    0x76 => Some(F(7))
    0x6C => Some(F(8))
    0x77 => Some(F(9))
    0x78 => Some(F(10))
    _ => None
  }
  if code is Some(c) {
    out.push(Key(@event.Key::of(c)))
  }
  3
}

///|
priv struct Csi {
  private_marker : Int32
  intermediate : Bool
  params : Array[Int32]
  last : Int32
  length : Int32
}

///|
fn Parser::step_csi(self : Parser, out : Array[@event.Event]) -> Int32 {
  // The Linux console spells F1..F5 as `CSI [ A` up to `CSI [ E`. In ECMA-48
  // the `[` closes the sequence and the letter is text, so it is read here,
  // before the scan, and only for the five letters that make it one.
  if self.pending() >= 3 && self.at(2) == 0x5B {
    // One more byte decides: five of them make the console's function keys,
    // anything else leaves the `[` as the end of a sequence, as it always was.
    if self.pending() < 4 {
      return 0
    }
    match self.at(3) {
      0x41 => {
        out.push(Key(@event.Key::of(F(1))))
        return 4
      }
      0x42 => {
        out.push(Key(@event.Key::of(F(2))))
        return 4
      }
      0x43 => {
        out.push(Key(@event.Key::of(F(3))))
        return 4
      }
      0x44 => {
        out.push(Key(@event.Key::of(F(4))))
        return 4
      }
      0x45 => {
        out.push(Key(@event.Key::of(F(5))))
        return 4
      }
      _ => ()
    }
  }
  match self.scan_csi() {
    None =>
      if self.pending() >= MAX_SEQ {
        out.push(Key(@event.Key::of(Escape)))
        1
      } else {
        0
      }
    Some(csi) => {
      self.emit_csi(csi, out)
      csi.length
    }
  }
}

///|
fn Parser::scan_csi(self : Parser) -> Csi? {
  let mut i = 2
  let mut marker = 0
  if i < self.pending() {
    let c = self.at(i)
    if c == 0x3C || c == 0x3F || c == 0x3D || c == 0x3E {
      marker = c
      i = i + 1
    }
  }
  let params : Array[Int32] = []
  let mut value = -1
  let mut intermediate = false
  while i < self.pending() {
    let c = self.at(i)
    if c >= 0x20 && c <= 0x2F {
      intermediate = true
      i = i + 1
    } else if c >= 0x30 && c <= 0x39 {
      value = (if value < 0 { 0 } else { value }) * 10 + (c - 0x30)
      i = i + 1
    } else if c == 0x3B || c == 0x3A {
      params.push(if value < 0 { 0 } else { value })
      value = -1
      i = i + 1
    } else if c >= 0x40 && c <= 0x7E {
      if value >= 0 {
        params.push(value)
      }
      return Some({
        private_marker: marker,
        intermediate,
        params,
        last: c,
        length: i + 1,
      })
    } else {
      return None
    }
  }
  None
}
