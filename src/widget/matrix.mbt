// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// How many columns there are: the widest row, or the header when it is
/// longer.
pub fn StatefulTable::columns(self : StatefulTable) -> Int32 {
  let mut widest = self.header.length()
  for row in self.rows {
    if row.length() > widest {
      widest = row.length()
    }
  }
  widest
}

///|
pub impl Widget for StatefulTable with fn render_line(self, row, size) {
  if size.width <= 0 || size.height <= 0 {
    return @strip.Strip::empty()
  }
  let head = if self.header.length() > 0 { 1 } else { 0 }
  if head > 0 && row == 0 {
    return self.header_row(size)
  }
  let body = at_least_zero(size.height - head)
  self.state.follow(body, self.rows.length())
  let at = self.state.offset + row - head
  if at < 0 || at >= self.rows.length() {
    return @strip.Strip::blank(size.width, self.style)
  }
  self.cell_row(self.rows[at], at, size)
}

///|
pub impl Widget for StatefulTable with fn hint(_self, size) {
  @geom.Size::new(size.width, size.height)
}

///|
pub impl Widget for StatefulTable with fn handle(self, ctx, msg) {
  let head = if self.header.length() > 0 { 1 } else { 0 }
  let body = at_least_zero(ctx.size.height - head)
  match msg {
    Focus(gained) => {
      self.focused = gained
      ctx.repaint()
      true
    }
    Key(key) => {
      if !key.mods.is_none() {
        return false
      }
      let (dy, dx) = match key.code {
        Up => (-1, 0)
        Down => (1, 0)
        Left => (0, -1)
        Right => (0, 1)
        PageUp => (-at_least_one(body - 1), 0)
        PageDown => (at_least_one(body - 1), 0)
        _ => return false
      }
      if self.state.move_by(dy, dx, self.rows.length(), self.columns()) {
        self.state.follow(body, self.rows.length())
        ctx.emit(
          CellHighlighted(
            id=ctx.id,
            row=self.state.row,
            column=self.state.column,
          ),
        )
        ctx.repaint()
      }
      true
    }
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          if head > 0 && mouse.y == 0 {
            match self.column_at(mouse.x, ctx.size.width) {
              Some(column) => ctx.emit(HeaderSelected(id=ctx.id, column~))
              None => ()
            }
            return true
          }
          let at = self.state.offset + mouse.y - head
          match self.column_at(mouse.x, ctx.size.width) {
            Some(column) =>
              if self.state.select(
                  at,
                  column,
                  self.rows.length(),
                  self.columns(),
                ) {
                self.state.follow(body, self.rows.length())
                ctx.emit(CellSelected(id=ctx.id, row=self.state.row, column~))
                ctx.repaint()
              }
            None => ()
          }
          true
        }
        ScrollUp =>
          if self.state.scroll_by(-1, self.rows.length()) {
            ctx.repaint()
            true
          } else {
            false
          }
        ScrollDown =>
          if self.state.scroll_by(1, self.rows.length()) {
            ctx.repaint()
            true
          } else {
            false
          }
        _ => false
      }
    _ => false
  }
}

///|
pub impl Widget for StatefulTable with fn focusable(_self) {
  true
}

///|
fn StatefulTable::header_row(
  self : StatefulTable,
  size : @geom.Size,
) -> @strip.Strip {
  let spans = self.spans(size.width)
  let segs : Array[@strip.Strip] = []
  for i in 0..<self.header.length() {
    let (_, width) = spans[i]
    let ink = if i == self.state.column {
      self.header_style.merge(self.column_highlight)
    } else {
      self.header_style
    }
    segs.push(
      @strip.Strip::of(clip_to(self.header[i], width), ink).pad_to(width, ink),
    )
  }
  @strip.Strip::join(segs).pad_to(size.width, self.style)
}

///|
fn StatefulTable::cell_row(
  self : StatefulTable,
  cells : Array[String],
  row : Int32,
  size : @geom.Size,
) -> @strip.Strip {
  let spans = self.spans(size.width)
  let segs : Array[@strip.Strip] = []
  for i in 0..<spans.length() {
    let (_, width) = spans[i]
    let text = if i < cells.length() { cells[i] } else { "" }
    let ink = if i == self.state.column && row == self.state.row {
      if self.focused {
        self.highlight
      } else {
        self.blurred_highlight
      }
    } else if i == self.state.column {
      self.column_highlight
    } else {
      self.style
    }
    segs.push(@strip.Strip::of(clip_to(text, width), ink).pad_to(width, ink))
  }
  @strip.Strip::join(segs).pad_to(size.width, self.style)
}

///|
/// Where each column starts and how wide it is: what the caller gave, or the
/// width shared out evenly.
fn StatefulTable::spans(
  self : StatefulTable,
  width : Int32,
) -> Array[(Int32, Int32)] {
  let count = self.columns()
  let out : Array[(Int32, Int32)] = []
  if count <= 0 {
    return out
  }
  let mut at = 0
  for i in 0..<count {
    let span = match self.widths {
      Some(given) => if i < given.length() { given[i] } else { 0 }
      None => width / count + (if i < width % count { 1 } else { 0 })
    }
    let span = if span < 0 { 0 } else { span }
    out.push((at, span))
    at = at + span
  }
  out
}

///|
fn StatefulTable::column_at(
  self : StatefulTable,
  x : Int32,
  width : Int32,
) -> Int32? {
  let spans = self.spans(width)
  for i in 0..<spans.length() {
    let (start, width) = spans[i]
    if width > 0 && x >= start && x < start + width {
      return Some(i)
    }
  }
  None
}

///|
fn max_offset(count : Int32, seen : Int32) -> Int32 {
  let slack = count - seen
  if slack < 0 {
    0
  } else {
    slack
  }
}

///|
pub extend ListState with Debug::{to_repr}

///|
pub extend ListState with Eq::{not_equal, equal}

///|
pub extend TableState with Debug::{to_repr}

///|
pub extend TableState with Eq::{not_equal, equal}

///|
pub extend StatefulList with Widget::{focusable, handle, hint, render_line}

///|
pub extend StatefulTable with Widget::{focusable, handle, hint, render_line}
