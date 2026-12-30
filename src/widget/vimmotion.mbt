// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn VimEditor::is_word_ch(code : Int32) -> Bool {
  (code >= 48 && code <= 57) ||
  (code >= 65 && code <= 90) ||
  (code >= 97 && code <= 122) ||
  code == 95
}

///|
fn VimEditor::word_bounds(line : String, col : Int32) -> (Int32, Int32) {
  let len = line.length()
  if len == 0 {
    return (0, 0)
  }
  let pos = if col >= len { len - 1 } else if col < 0 { 0 } else { col }
  let (c0, _) = @strip.code_at(line, pos)
  let in_word = VimEditor::is_word_ch(c0)
  let mut start = pos
  while start > 0 {
    let p = prev_char(line, start)
    let (cp, _) = @strip.code_at(line, p)
    if VimEditor::is_word_ch(cp) == in_word && cp != 32 && cp != 9 {
      start = p
    } else {
      break
    }
  }
  let mut end = pos
  while end < len {
    let (ce, used) = @strip.code_at(line, end)
    if VimEditor::is_word_ch(ce) == in_word && ce != 32 && ce != 9 {
      end = end + used
    } else {
      break
    }
  }
  (start, end)
}

///|
fn VimEditor::motion_word_forward(self : VimEditor) -> Unit {
  let line = self.area.lines[self.area.row]
  let len = line.length()
  let mut col = self.area.col
  if col >= len {
    if self.area.row + 1 < self.area.lines.length() {
      self.area.row = self.area.row + 1
      self.area.col = 0
    }
    return
  }
  let (c0, u0) = @strip.code_at(line, col)
  if VimEditor::is_word_ch(c0) {
    while col < len {
      let (c, u) = @strip.code_at(line, col)
      if !VimEditor::is_word_ch(c) {
        break
      }
      col = col + u
    }
  } else if c0 != 32 && c0 != 9 {
    col = col + u0
  }
  while col < len {
    let (c, u) = @strip.code_at(line, col)
    if c != 32 && c != 9 {
      break
    }
    col = col + u
  }
  self.area.col = col
}

///|
fn VimEditor::motion_word_end(self : VimEditor) -> Unit {
  let line = self.area.lines[self.area.row]
  let len = line.length()
  let mut col = self.area.col
  if col + 1 < len {
    col = next_char(line, col)
  }
  while col < len {
    let (c, u) = @strip.code_at(line, col)
    if c != 32 && c != 9 {
      break
    }
    col = col + u
  }
  let mut last = col
  while col < len {
    let (c, u) = @strip.code_at(line, col)
    if !VimEditor::is_word_ch(c) {
      break
    }
    last = col
    col = col + u
  }
  self.area.col = last
}

///|
fn VimEditor::delete_word_once(self : VimEditor) -> Unit {
  let r = self.area.row
  let start = self.area.col
  let line = self.area.lines[r]
  if start >= line.length() {
    if r + 1 < self.area.lines.length() {
      let next = self.area.lines[r + 1]
      self.area.lines[r] = line + next
      ignore(self.area.lines.remove(r + 1))
    }
    return
  }
  self.motion_word_forward()
  let end = if self.area.row == r { self.area.col } else { line.length() }
  self.area.row = r
  self.area.col = start
  let removed = line[start:end].to_owned()
  self.yank = self.yank + removed
  self.area.lines[r] = line[0:start].to_owned() + line[end:].to_owned()
}

///|
fn VimEditor::indent_selected_lines(self : VimEditor) -> Unit {
  let r0 = if self.area.anchor_row < self.area.row {
    self.area.anchor_row
  } else {
    self.area.row
  }
  let r1 = if self.area.anchor_row > self.area.row {
    self.area.anchor_row
  } else {
    self.area.row
  }
  let pad = spaces(self.area.indent_width)
  for r in r0..<=r1 {
    if r >= 0 && r < self.area.lines.length() {
      self.area.lines[r] = pad + self.area.lines[r]
    }
  }
}

///|
fn VimEditor::handle_visual(
  self : VimEditor,
  ctx : Ctx,
  key : @event.Key,
) -> Bool {
  match key.code {
    Escape => {
      self.state = Normal
      self.area.selecting = false
      ctx.repaint()
      true
    }
    Char(0x6A) | Down => {
      self.area.cursor_down(true)
      ctx.repaint()
      true
    }
    Char(0x6B) | Up => {
      self.area.cursor_up(true)
      ctx.repaint()
      true
    }
    Char(0x68) | Left => {
      self.area.cursor_left(true)
      ctx.repaint()
      true
    }
    Char(0x6C) | Right => {
      self.area.cursor_right(true)
      ctx.repaint()
      true
    }
    Char(0x3E) => {
      self.snapshot()
      self.indent_selected_lines()
      self.state = Normal
      self.area.selecting = false
      ctx.emit(Changed(id=ctx.id, value=self.area.text()))
      ctx.repaint()
      true
    }
    Char(0x64) => {
      self.snapshot()
      self.yank = self.area.selected_text()
      self.yank_lines = self.state == VisualLine
      let _ = self.area.delete_selection()
      self.state = Normal
      ctx.emit(Changed(id=ctx.id, value=self.area.text()))
      ctx.repaint()
      true
    }
    Char(0x79) => {
      self.yank = self.area.selected_text()
      self.yank_lines = self.state == VisualLine
      self.state = Normal
      self.area.selecting = false
      ctx.repaint()
      true
    }
    _ => false
  }
}
