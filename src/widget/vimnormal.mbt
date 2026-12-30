// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
