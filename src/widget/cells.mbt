// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn DataTable::shift_x(
  self : DataTable,
  ctx : Ctx,
  size~ : @geom.Size,
  by~ : Int32,
) -> Unit {
  let span = self.content_width() - size.width
  if span <= 0 {
    return
  }
  let mut next = self.offset_x + by
  if next > span {
    next = span
  }
  if next < 0 {
    next = 0
  }
  if next != self.offset_x {
    self.offset_x = next
    ctx.repaint()
  }
}

///|
fn DataTable::page_step(self : DataTable) -> Int32 {
  let top = if self.show_header { 1 } else { 0 }
  let view = self.seen - top
  if view > 1 {
    view - 1
  } else {
    1
  }
}

///|
fn DataTable::scroll_by(self : DataTable, ctx : Ctx, lines : Int32) -> Unit {
  let top = if self.show_header { 1 } else { 0 }
  let view = self.seen - top
  let total = self.rows.length()
  if view <= 0 {
    return
  }
  let mut next = self.offset_y + lines
  if next > total - view {
    next = total - view
  }
  if next < 0 {
    next = 0
  }
  if next != self.offset_y {
    self.offset_y = next
    ctx.emit(Scrolled(id=ctx.id, x=self.offset_x, y=self.offset_y))
    ctx.repaint()
  }
}

///|
pub impl Widget for DataTable with fn handle(self, ctx, msg) {
  match msg {
    Focus(on) => {
      self.focused = on
      ctx.repaint()
      true
    }
    Key(k) =>
      match k.code {
        Enter => {
          self.emit_selected(ctx)
          true
        }
        Up =>
          match self.cursor_type {
            Column => {
              self.scroll_by(ctx, -1)
              true
            }
            _ => {
              self.step_cursor(ctx, -1, 0)
              true
            }
          }
        Down =>
          match self.cursor_type {
            Column => {
              self.scroll_by(ctx, 1)
              true
            }
            _ => {
              self.step_cursor(ctx, 1, 0)
              true
            }
          }
        Left =>
          match self.cursor_type {
            Row => {
              self.shift_x(ctx, size=ctx.size, by=-1)
              true
            }
            _ => {
              self.step_cursor(ctx, 0, -1)
              true
            }
          }
        Right =>
          match self.cursor_type {
            Row => {
              self.shift_x(ctx, size=ctx.size, by=1)
              true
            }
            _ => {
              self.step_cursor(ctx, 0, 1)
              true
            }
          }
        PageUp => {
          self.step_cursor(ctx, -self.page_step(), 0)
          true
        }
        PageDown => {
          self.step_cursor(ctx, self.page_step(), 0)
          true
        }
        Home => {
          if k.mods.ctrl {
            self.cursor_row = 0
            self.offset_y = 0
            ctx.repaint()
          } else {
            self.cursor_col = 0
            self.offset_x = 0
            ctx.repaint()
          }
          true
        }
        End => {
          let cols = self.columns.length()
          let rows = self.rows.length()
          if k.mods.ctrl {
            if rows > 0 {
              self.cursor_row = rows - 1
              self.keep_visible(size=ctx.size)
              ctx.repaint()
            }
          } else if cols > 0 {
            self.cursor_col = cols - 1
            self.keep_visible(size=ctx.size)
            ctx.repaint()
          }
          true
        }
        _ => false
      }
    Mouse(m) =>
      match m.kind {
        Move => {
          let row = self.row_at(m.y)
          let col = self.col_at(m.x)
          if row != self.hover_row || col != self.hover_col {
            self.hover_row = row
            self.hover_col = col
            if row >= 0 && self.cursor_type != None {
              match self.cursor_type {
                Cell => ctx.emit(CellHighlighted(id=ctx.id, row~, column=col))
                Row => ctx.emit(Highlighted(id=ctx.id, index=row))
                Column => ctx.emit(Highlighted(id=ctx.id, index=col))
                None => ()
              }
            }
            ctx.repaint()
          }
          true
        }
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          let row = self.row_at(m.y)
          let col = self.col_at(m.x)
          if row == -1 && self.show_header && col >= 0 {
            ctx.emit(HeaderSelected(id=ctx.id, column=col))
            return true
          }
          if col == -1 && row >= 0 {
            ctx.emit(Selected(id=ctx.id, index=row))
            return true
          }
          if row < 0 || col < 0 {
            return true
          }
          if !self.show_cursor || self.cursor_type == None {
            return true
          }
          let same = row == self.cursor_row && col == self.cursor_col
          self.cursor_row = row
          self.cursor_col = col
          self.hover_row = -1
          self.hover_col = -1
          if same {
            self.emit_selected(ctx)
          } else {
            self.emit_highlight(ctx)
            self.keep_visible(size=ctx.size)
            ctx.repaint()
          }
          true
        }
        ScrollUp => {
          self.scroll_by(ctx, -self.page_step())
          true
        }
        ScrollDown => {
          self.scroll_by(ctx, self.page_step())
          true
        }
        _ => false
      }
    _ => false
  }
}

///|
pub extend DataTable with Widget::{focusable, handle, hint, render_line}
