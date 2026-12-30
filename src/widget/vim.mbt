// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Editor keybinding mode.
#derive(Eq, Debug)
pub(all) enum EditMode {
  Standard
  Vim
}

///|
pub extend EditMode with Debug::{to_repr}

///|
pub extend EditMode with Eq::{equal, not_equal}

///|
/// Active modal state for `VimEditor`.
#derive(Eq, Debug)
pub(all) enum VimState {
  Normal
  Insert
  Visual
  VisualLine
}

///|
pub extend VimState with Debug::{to_repr}

///|
pub extend VimState with Eq::{equal, not_equal}

///|
/// Short status-line label for the current Vim mode.
pub fn VimState::label(self : VimState) -> String {
  match self {
    Normal => "NORMAL"
    Insert => "INSERT"
    Visual => "VISUAL"
    VisualLine => "V-LINE"
  }
}

///|
/// Modal Vim editing wrapper around `TextArea` with numeric counts, operators,
/// visual line selection, yank/paste and undo/redo.
pub struct VimEditor {
  area : TextArea
  mut state : VimState
  mut count : Int32
  mut pending : String
  mut yank : String
  mut yank_lines : Bool
  status_style : @style.Style
}

///|
pub fn VimEditor::new(
  text~ : String = "",
  indent_width~ : Int32 = 2,
  show_line_numbers~ : Bool = true,
  style~ : @style.Style = @style.default,
  cursor_style~ : @style.Style = @style.Style::new(reverse=true),
  selection_style~ : @style.Style = @style.Style::new(reverse=true),
  status_style~ : @style.Style = @style.Style::new(reverse=true, bold=true),
) -> VimEditor {
  {
    area: TextArea::new(
      text~,
      indent_width~,
      show_line_numbers~,
      style~,
      cursor_style~,
      selection_style~,
    ),
    state: Normal,
    count: 0,
    pending: "",
    yank: "",
    yank_lines: false,
    status_style,
  }
}

///|
pub fn VimEditor::state(self : VimEditor) -> VimState {
  self.state
}

///|
pub fn VimEditor::mode_label(self : VimEditor) -> String {
  self.state.label()
}

///|
pub fn VimEditor::text(self : VimEditor) -> String {
  self.area.text()
}

///|
pub fn VimEditor::cursor(self : VimEditor) -> (Int32, Int32) {
  self.area.cursor()
}

///|
pub fn VimEditor::area(self : VimEditor) -> TextArea {
  self.area
}

///|
fn VimEditor::take_count(self : VimEditor) -> Int32 {
  let n = if self.count > 0 { self.count } else { 1 }
  self.count = 0
  n
}

///|
fn VimEditor::snapshot(self : VimEditor) -> Unit {
  self.area.run = false
  self.area.checkpoint()
}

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

///|
fn VimEditor::handle_normal(
  self : VimEditor,
  ctx : Ctx,
  key : @event.Key,
) -> Bool {
  if key.mods.ctrl {
    return match key.code {
      Char(0x72) => {
        if self.area.redo() {
          ctx.emit(Changed(id=ctx.id, value=self.area.text()))
          ctx.repaint()
        }
        true
      }
      _ => false
    }
  }
  match key.code {
    Escape => {
      self.count = 0
      self.pending = ""
      ctx.repaint()
      true
    }
    Char(code) if code >= 49 && code <= 57 => {
      self.count = self.count * 10 + (code - 48)
      true
    }
    Char(48) if self.count > 0 => {
      self.count = self.count * 10
      true
    }
    Char(0x69) =>
      if self.pending == "c" {
        self.pending = "ci"
        true
      } else {
        self.count = 0
        self.pending = ""
        self.snapshot()
        self.state = Insert
        ctx.repaint()
        true
      }
    Char(0x61) => {
      self.count = 0
      self.pending = ""
      self.snapshot()
      self.area.cursor_right(false)
      self.state = Insert
      ctx.repaint()
      true
    }
    Char(0x49) => {
      self.count = 0
      self.pending = ""
      self.snapshot()
      self.area.col = 0
      self.state = Insert
      ctx.repaint()
      true
    }
    Char(0x41) => {
      self.count = 0
      self.pending = ""
      self.snapshot()
      self.area.cursor_end(false)
      self.state = Insert
      ctx.repaint()
      true
    }
    Char(0x6F) => {
      self.count = 0
      self.pending = ""
      self.snapshot()
      let r = self.area.row
      self.area.lines.insert(r + 1, "")
      self.area.row = r + 1
      self.area.col = 0
      self.state = Insert
      ctx.emit(Changed(id=ctx.id, value=self.area.text()))
      ctx.repaint()
      true
    }
    Char(0x4F) => {
      self.count = 0
      self.pending = ""
      self.snapshot()
      let r = self.area.row
      self.area.lines.insert(r, "")
      self.area.col = 0
      self.state = Insert
      ctx.emit(Changed(id=ctx.id, value=self.area.text()))
      ctx.repaint()
      true
    }
    Char(0x76) => {
      self.count = 0
      self.pending = ""
      self.area.anchor_row = self.area.row
      self.area.anchor_col = self.area.col
      self.area.selecting = true
      self.state = Visual
      ctx.repaint()
      true
    }
    Char(0x56) => {
      self.count = 0
      self.pending = ""
      self.area.anchor_row = self.area.row
      self.area.anchor_col = 0
      self.area.col = self.area.lines[self.area.row].length()
      self.area.selecting = true
      self.state = VisualLine
      ctx.repaint()
      true
    }
    Char(0x68) | Left => {
      let n = self.take_count()
      for _ in 0..<n {
        self.area.cursor_left(false)
      }
      ctx.repaint()
      true
    }
    Char(0x6A) | Down => {
      let n = self.take_count()
      for _ in 0..<n {
        self.area.cursor_down(false)
      }
      ctx.repaint()
      true
    }
    Char(0x6B) | Up => {
      let n = self.take_count()
      for _ in 0..<n {
        self.area.cursor_up(false)
      }
      ctx.repaint()
      true
    }
    Char(0x6C) | Right => {
      let n = self.take_count()
      for _ in 0..<n {
        self.area.cursor_right(false)
      }
      ctx.repaint()
      true
    }
    Char(0x30) => {
      self.count = 0
      self.area.col = 0
      ctx.repaint()
      true
    }
    Char(0x24) => {
      self.count = 0
      self.area.cursor_end(false)
      ctx.repaint()
      true
    }
    Char(0x77) => {
      if self.pending == "d" {
        let n = self.take_count()
        self.pending = ""
        self.snapshot()
        self.yank = ""
        self.yank_lines = false
        for _ in 0..<n {
          self.delete_word_once()
        }
        ctx.emit(Changed(id=ctx.id, value=self.area.text()))
      } else if self.pending == "ci" {
        self.count = 0
        self.pending = ""
        self.snapshot()
        let r = self.area.row
        let line = self.area.lines[r]
        let (s, e) = VimEditor::word_bounds(line, self.area.col)
        self.yank = line[s:e].to_owned()
        self.yank_lines = false
        self.area.lines[r] = line[0:s].to_owned() + line[e:].to_owned()
        self.area.col = s
        self.state = Insert
        ctx.emit(Changed(id=ctx.id, value=self.area.text()))
      } else {
        let n = self.take_count()
        for _ in 0..<n {
          self.motion_word_forward()
        }
      }
      ctx.repaint()
      true
    }
    Char(0x62) => {
      let n = self.take_count()
      for _ in 0..<n {
        let (r, c) = self.area.word_left()
        self.area.move_to(r, c, select=false)
      }
      ctx.repaint()
      true
    }
    Char(0x65) => {
      let n = self.take_count()
      for _ in 0..<n {
        self.motion_word_end()
      }
      ctx.repaint()
      true
    }
    Char(0x67) =>
      if self.pending == "g" {
        self.pending = ""
        self.count = 0
        self.area.move_to(0, 0, select=false)
        ctx.repaint()
        true
      } else {
        self.pending = "g"
        true
      }
    Char(0x47) => {
      self.pending = ""
      self.count = 0
      let last = self.area.lines.length() - 1
      self.area.move_to(last, 0, select=false)
      ctx.repaint()
      true
    }
    Char(0x63) => {
      self.pending = "c"
      true
    }
    Char(0x64) =>
      if self.pending == "d" {
        let n = self.take_count()
        self.pending = ""
        self.snapshot()
        let kept : Array[String] = []
        for _ in 0..<n {
          let r = self.area.row
          if r >= 0 && r < self.area.lines.length() {
            kept.push(self.area.lines[r])
            self.area.delete_line()
          }
        }
        self.yank = kept.join("\n")
        self.yank_lines = true
        ctx.emit(Changed(id=ctx.id, value=self.area.text()))
        ctx.repaint()
        true
      } else {
        self.pending = "d"
        true
      }
    Char(0x79) =>
      if self.pending == "y" {
        self.pending = ""
        self.count = 0
        self.yank = self.area.lines[self.area.row]
        self.yank_lines = true
        true
      } else {
        self.pending = "y"
        true
      }
    Char(0x78) => {
      let n = self.take_count()
      self.snapshot()
      for _ in 0..<n {
        self.area.delete_right()
      }
      ctx.emit(Changed(id=ctx.id, value=self.area.text()))
      ctx.repaint()
      true
    }
    Char(0x70) => {
      self.count = 0
      if self.yank.length() > 0 {
        self.snapshot()
        if self.yank_lines {
          let lines = line_pieces(self.yank)
          let at = self.area.row + 1
          for i in 0..<lines.length() {
            self.area.lines.insert(at + i, lines[i])
          }
          self.area.row = at
          self.area.col = 0
        } else {
          self.area.cursor_right(false)
          self.area.insert_text(self.yank)
        }
        ctx.emit(Changed(id=ctx.id, value=self.area.text()))
        ctx.repaint()
      }
      true
    }
    Char(0x75) => {
      self.count = 0
      self.pending = ""
      if self.area.undo() {
        ctx.emit(Changed(id=ctx.id, value=self.area.text()))
        ctx.repaint()
      }
      true
    }
    _ => {
      self.pending = ""
      self.count = 0
      false
    }
  }
}

///|
/// Feed a key event directly to this Vim editor (handy for headless tests).
pub fn VimEditor::feed(self : VimEditor, key : @event.Key) -> Bool {
  let ctx = Ctx::new(0, @geom.Size::new(80, 24), focused=true)
  self.handle(ctx, Key(key))
}

///|
pub impl Widget for VimEditor with fn render_line(self, row, size) {
  if size.height <= 1 {
    return self.area.render_line(row, size)
  }
  let body_h = size.height - 1
  if row < body_h {
    return self.area.render_line(row, @geom.Size::new(size.width, body_h))
  }
  let badge = " " + self.state.label() + " "
  @strip.Strip::of(badge, self.status_style).pad_to(
    size.width,
    self.status_style,
  )
}

///|
pub impl Widget for VimEditor with fn hint(self, size) {
  let inner = self.area.hint(size)
  @geom.Size::new(inner.width, inner.height + 1)
}

///|
pub impl Widget for VimEditor with fn handle(self, ctx, msg) {
  match msg {
    Focus(gained) => self.area.handle(ctx, Focus(gained))
    Key(key) =>
      match self.state {
        Normal => self.handle_normal(ctx, key)
        Visual | VisualLine => self.handle_visual(ctx, key)
        Insert =>
          match key.code {
            Escape => {
              self.state = Normal
              self.area.run = false
              if self.area.col > 0 {
                self.area.cursor_left(false)
              }
              ctx.repaint()
              true
            }
            _ => self.area.handle(ctx, Key(key))
          }
      }
    other => self.area.handle(ctx, other)
  }
}

///|
pub impl Widget for VimEditor with fn focusable(_self) {
  true
}

///|
pub impl Widget for VimEditor with fn caret(self, size) {
  let body_h = if size.height > 1 { size.height - 1 } else { size.height }
  Widget::caret(self.area, @geom.Size::new(size.width, body_h))
}

///|
pub extend VimEditor with Widget::{caret, focusable, handle, hint, render_line}
