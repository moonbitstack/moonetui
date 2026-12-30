// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
pub(all) struct Cell {
  text : String
  style : @style.Style
}

///|
/// The screen an escape stream draws. It reads the ECMA-48 subset a full-screen
/// application writes and skips string sequences (OSC, DCS, APC, PM, SOS) whole;
/// a sequence cut off at the end of a write is finished by the next.
struct Grid {
  mut width : Int32
  mut height : Int32
  mut cells : Array[Cell]
  mut dirty : Array[Bool]
  mut cursor_x : Int32
  mut cursor_y : Int32
  mut current : @style.Style
  mut pending : String
  modes : Map[Int32, Bool]
}

///|
pub fn Grid::new(width : Int32, height : Int32) -> Grid {
  let grid = {
    width,
    height,
    cells: [],
    dirty: [],
    cursor_x: 0,
    cursor_y: 0,
    current: @style.default,
    pending: "",
    modes: {},
  }
  grid.resize(width, height)
  grid
}

///|
pub fn Grid::width(self : Grid) -> Int32 {
  self.width
}

///|
pub fn Grid::height(self : Grid) -> Int32 {
  self.height
}

///|
/// Where the next character will land, as `(x, y)` from the top left.
pub fn Grid::cursor(self : Grid) -> (Int32, Int32) {
  (self.cursor_x, self.cursor_y)
}

///|
/// Whether DEC private mode `n` is set: 25 shows the cursor, 1000 to 1003 report
/// the mouse, 1006 reports it in SGR form, 2004 brackets pastes. A terminal
/// starts with the cursor shown and everything else off.
pub fn Grid::mode(self : Grid, n : Int32) -> Bool {
  match self.modes.get(n) {
    Some(on) => on
    None => n == 25
  }
}

///|
pub fn Grid::resize(self : Grid, width : Int32, height : Int32) -> Unit {
  self.width = if width < 1 { 1 } else { width }
  self.height = if height < 1 { 1 } else { height }
  let count = self.width * self.height
  self.cells = Array::make(count, blank(@style.default))
  self.dirty = Array::make(count, true)
  self.cursor_x = 0
  self.cursor_y = 0
}

///|
pub fn Grid::at(self : Grid, x : Int32, y : Int32) -> Cell {
  if x < 0 || x >= self.width || y < 0 || y >= self.height {
    return blank(@style.default)
  }
  self.cells[y * self.width + x]
}

///|
pub fn Grid::rows(self : Grid) -> Array[String] {
  Array::makei(self.height, y => {
    let line = StringBuilder()
    for x in 0..<self.width {
      line.write_string(self.at(x, y).text)
    }
    line.to_string()
  })
}

///|
/// The cells that changed since the last call, as `(x, y)`, row by row.
pub fn Grid::take_dirty(self : Grid) -> Array[(Int32, Int32)] {
  let out : Array[(Int32, Int32)] = []
  for i, d in self.dirty {
    if d {
      out.push((i % self.width, i / self.width))
      self.dirty[i] = false
    }
  }
  out
}

///|
pub fn Grid::dirty_all(self : Grid) -> Unit {
  self.dirty.fill(true)
}

///|
pub fn Grid::write(self : Grid, incoming : String) -> Unit {
  let text = if self.pending.length() > 0 {
    self.pending + incoming
  } else {
    incoming
  }
  self.pending = ""
  let mut i = 0
  while i < text.length() {
    let unit = text[i].to_int()
    if unit == 0x1B {
      let used = self.escape(text, i)
      if used == 0 {
        self.pending = text[i:].to_owned()
        return
      }
      i = i + used
      continue
    }
    let (code, used) = @strip.code_at(text, i)
    match code {
      0x0A => {
        self.cursor_x = 0
        self.line_feed()
      }
      0x0D => self.cursor_x = 0
      0x08 => if self.cursor_x > 0 { self.cursor_x -= 1 }
      0x09 =>
        self.cursor_x = @cmp.minimum(
          (self.cursor_x / 8 + 1) * 8,
          self.width - 1,
        )
      _ if code >= 0x20 => self.put(code, text[i:i + used].to_owned())
      _ => ()
    }
    i = i + used
  }
}

///|
fn blank(style : @style.Style) -> Cell {
  { text: " ", style, }
}

///|
fn Grid::set(self : Grid, x : Int32, y : Int32, cell : Cell) -> Unit {
  let at = y * self.width + x
  self.cells[at] = cell
  self.dirty[at] = true
}

///|
/// Move down a row, scrolling the screen up when the cursor is on the last one.
fn Grid::line_feed(self : Grid) -> Unit {
  if self.cursor_y + 1 < self.height {
    self.cursor_y += 1
    return
  }
  let w = self.width
  for at in 0..<(self.cells.length() - w) {
    self.cells[at] = self.cells[at + w]
  }
  for at in (self.cells.length() - w)..<self.cells.length() {
    self.cells[at] = blank(self.current)
  }
  self.dirty_all()
  self.cursor_y = self.height - 1
}

///|
fn Grid::put(self : Grid, code : Int32, body : String) -> Unit {
  let width = @strip.cell_width(code)
  if width == 0 {
    let x = self.cursor_x - 1
    if x >= 0 && x < self.width {
      let old = self.at(x, self.cursor_y)
      self.set(x, self.cursor_y, { ..old, text: old.text + body, })
    }
    return
  }
  if self.cursor_x + width > self.width {
    self.cursor_x = 0
    self.line_feed()
  }
  self.set(self.cursor_x, self.cursor_y, { text: body, style: self.current, })
  if width == 2 {
    self.set(self.cursor_x + 1, self.cursor_y, {
      text: "",
      style: self.current,
    })
  }
  self.cursor_x += width
}
