// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn DataTable::row_at(self : DataTable, y : Int32) -> Int32 {
  let top = if self.show_header { 1 } else { 0 }
  if y < top {
    return -1
  }
  y - top + self.offset_y
}

///|
pub impl Widget for DataTable with fn render_line(self, row, size) {
  self.seen = size.height
  if row < 0 {
    return @strip.Strip::blank(size.width, self.style)
  }
  let top = if self.show_header { 1 } else { 0 }
  if self.show_header && row == 0 {
    let pieces : Array[@strip.Strip] = []
    if self.labels_shown() {
      pieces.push(
        @strip.Strip::blank(
          self.label_width() + 2 * self.cell_padding,
          self.header_style,
        ),
      )
    }
    let count = self.columns.length()
    for i in 0..<count {
      let style = if self.cursor_type == Column &&
        self.show_cursor &&
        i == self.cursor_col {
        self.header_style.merge(self.cursor_style)
      } else {
        self.header_style
      }
      pieces.push(
        self.cell_strip(
          self.columns[i].label,
          self.column_width(i),
          self.columns[i].align,
          style,
        ),
      )
    }
    let line = @strip.Strip::join(pieces)
    return line
      .crop(self.offset_x, self.offset_x + size.width)
      .pad_to(size.width, self.header_style)
  }
  let data = row - top + self.offset_y
  if data < 0 || data >= self.rows.length() {
    return @strip.Strip::blank(size.width, self.style)
  }
  let row_data = self.rows[data]
  let base = self.row_base(data)
  let pieces : Array[@strip.Strip] = []
  if self.labels_shown() {
    pieces.push(
      @strip.Strip::join([
        @strip.Strip::blank(self.cell_padding, self.label_style),
        align_line(row_data.label, self.label_width(), Left, self.label_style),
        @strip.Strip::blank(self.cell_padding, self.label_style),
      ]),
    )
  }
  let count = self.columns.length()
  for i in 0..<count {
    let text = if i < row_data.cells.length() { row_data.cells[i] } else { "" }
    pieces.push(
      self.cell_strip(
        text,
        self.column_width(i),
        self.columns[i].align,
        self.cell_style(data, i, base),
      ),
    )
  }
  let line = @strip.Strip::join(pieces)
  line.crop(self.offset_x, self.offset_x + size.width).pad_to(size.width, base)
}

///|
pub impl Widget for DataTable with fn hint(self, _size) {
  @geom.Size::new(self.content_width(), self.line_count())
}

///|
pub impl Widget for DataTable with fn focusable(_self) {
  true
}

///|
fn DataTable::emit_highlight(self : DataTable, ctx : Ctx) -> Unit {
  if self.rows.length() == 0 {
    return
  }
  match self.cursor_type {
    Cell =>
      ctx.emit(
        CellHighlighted(id=ctx.id, row=self.cursor_row, column=self.cursor_col),
      )
    Row => ctx.emit(Highlighted(id=ctx.id, index=self.cursor_row))
    Column => ctx.emit(Highlighted(id=ctx.id, index=self.cursor_col))
    None => ()
  }
}

///|
fn DataTable::emit_selected(self : DataTable, ctx : Ctx) -> Unit {
  if self.rows.length() == 0 {
    return
  }
  match self.cursor_type {
    Cell =>
      ctx.emit(
        CellSelected(id=ctx.id, row=self.cursor_row, column=self.cursor_col),
      )
    Row => ctx.emit(Selected(id=ctx.id, index=self.cursor_row))
    Column => ctx.emit(Selected(id=ctx.id, index=self.cursor_col))
    None => ()
  }
}

///|
fn DataTable::step_cursor(
  self : DataTable,
  ctx : Ctx,
  row : Int32,
  col : Int32,
) -> Unit {
  let rows = self.rows.length()
  let cols = self.columns.length()
  if rows == 0 || cols == 0 {
    return
  }
  let mut moved = false
  if row != 0 && self.cursor_type != Column {
    let next = self.cursor_row + row
    if next < 0 {
      self.cursor_row = 0
    } else if next > rows - 1 {
      self.cursor_row = rows - 1
    } else {
      self.cursor_row = next
    }
    moved = true
  }
  if col != 0 && self.cursor_type != Row {
    let next = self.cursor_col + col
    if next < 0 {
      self.cursor_col = 0
    } else if next > cols - 1 {
      self.cursor_col = cols - 1
    } else {
      self.cursor_col = next
    }
    moved = true
  }
  if moved {
    self.hover_row = -1
    self.hover_col = -1
    self.emit_highlight(ctx)
    self.keep_visible(size=ctx.size)
    ctx.repaint()
  }
}

///|
fn DataTable::keep_visible(self : DataTable, size~ : @geom.Size) -> Unit {
  self.seen = size.height
  let top = if self.show_header { 1 } else { 0 }
  let view = size.height - top
  if view > 0 {
    if self.cursor_row < self.offset_y {
      self.offset_y = self.cursor_row
    }
    if self.cursor_row > self.offset_y + view - 1 {
      self.offset_y = self.cursor_row - view + 1
    }
    if self.offset_y < 0 {
      self.offset_y = 0
    }
  }
  if self.cursor_type == Row || self.cursor_type == None {
    return
  }
  let mut before = if self.show_row_labels {
    self.label_width() + 2 * self.cell_padding
  } else {
    0
  }
  let mut at = 0
  while at < self.cursor_col {
    before = before + self.column_width(at) + 2 * self.cell_padding
    at = at + 1
  }
  let cell_end = before +
    self.column_width(self.cursor_col) +
    2 * self.cell_padding
  if before < self.offset_x {
    self.offset_x = before
  }
  if cell_end > self.offset_x + size.width {
    self.offset_x = cell_end - size.width
  }
  if self.offset_x < 0 {
    self.offset_x = 0
  }
}
