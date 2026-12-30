// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn number(text : String) -> Double? {
  Some(@string.parse_double(text.trim()) catch { _ => return None })
}

///|
/// Sort the rows by column `col`, keeping rows that compare equal in the order
/// they were in.
pub fn DataTable::sort(
  self : DataTable,
  col : Int32,
  reverse~ : Bool = false,
) -> Unit {
  if col < 0 || col >= self.columns.length() {
    return
  }
  let keyed = self.rows.mapi((i, row) => (i, row))
  keyed.sort_by((a, b) => {
    let order = cell_order(a.1.cells[col], b.1.cells[col])
    if order != 0 {
      if reverse {
        -order
      } else {
        order
      }
    } else {
      a.0 - b.0
    }
  })
  for i, pair in keyed {
    self.rows[i] = pair.1
  }
  self.hover_row = -1
  self.hover_col = -1
}

///|
pub fn DataTable::cursor_row(self : DataTable) -> Int32 {
  self.cursor_row
}

///|
pub fn DataTable::cursor_col(self : DataTable) -> Int32 {
  self.cursor_col
}

///|
pub fn DataTable::move_cursor(
  self : DataTable,
  row~ : Int32,
  column~ : Int32,
) -> Unit {
  let rows = self.rows.length()
  if rows > 0 {
    if row > rows - 1 {
      self.cursor_row = rows - 1
    } else if row < 0 {
      self.cursor_row = 0
    } else {
      self.cursor_row = row
    }
  }
  let cols = self.columns.length()
  if cols > 0 {
    if column > cols - 1 {
      self.cursor_col = cols - 1
    } else if column < 0 {
      self.cursor_col = 0
    } else {
      self.cursor_col = column
    }
  }
  self.hover_row = -1
  self.hover_col = -1
}

///|
fn DataTable::labels_shown(self : DataTable) -> Bool {
  if !self.show_row_labels {
    return false
  }
  let mut found = false
  for row in self.rows {
    if row.label != "" {
      found = true
    }
  }
  found
}

///|
fn DataTable::label_width(self : DataTable) -> Int32 {
  if !self.show_row_labels {
    return 0
  }
  let mut widest = 0
  for row in self.rows {
    let cells = @strip.str_cells(row.label)
    if cells > widest {
      widest = cells
    }
  }
  widest
}

///|
pub fn DataTable::column_width(self : DataTable, col : Int32) -> Int32 {
  if col < 0 || col >= self.columns.length() {
    return 0
  }
  let column = self.columns[col]
  if column.width > 0 {
    return column.width
  }
  let mut widest = @strip.str_cells(column.label)
  for row in self.rows {
    if col < row.cells.length() {
      let cells = @strip.str_cells(row.cells[col])
      if cells > widest {
        widest = cells
      }
    }
  }
  if widest < 1 {
    return 1
  }
  widest
}

///|
pub fn DataTable::content_width(self : DataTable) -> Int32 {
  let mut total = self.label_width()
  if self.labels_shown() {
    total = total + 2 * self.cell_padding
  }
  let count = self.columns.length()
  for i in 0..<count {
    total = total + self.column_width(i) + 2 * self.cell_padding
  }
  total
}

///|
pub fn DataTable::line_count(self : DataTable) -> Int32 {
  self.rows.length() + (if self.show_header { 1 } else { 0 })
}

///|
fn DataTable::cell_hits(
  self : DataTable,
  row : Int32,
  col : Int32,
  target_row : Int32,
  target_col : Int32,
) -> Bool {
  match self.cursor_type {
    Cell => target_row == row && target_col == col
    Row => target_row == row
    Column => target_col == col
    None => false
  }
}

///|
/// The style of one cell: the row's own, with the cursor or the hover laid over
/// it, so a cursor with a colour of its own is not hidden by a striped row.
fn DataTable::cell_style(
  self : DataTable,
  row : Int32,
  col : Int32,
  base : @style.Style,
) -> @style.Style {
  if self.show_cursor &&
    self.cell_hits(row, col, self.cursor_row, self.cursor_col) {
    return base.merge(self.cursor_style)
  }
  if self.hover_row >= 0 &&
    self.cell_hits(row, col, self.hover_row, self.hover_col) {
    return base.merge(self.hover_style)
  }
  base
}

///|
fn DataTable::row_base(self : DataTable, row : Int32) -> @style.Style {
  if self.zebra && row % 2 == 1 {
    return self.odd_style.merge(self.style)
  }
  if self.zebra {
    return self.even_style.merge(self.style)
  }
  self.style
}

///|
fn DataTable::cell_strip(
  self : DataTable,
  text : String,
  width : Int32,
  align : Align,
  cell_style : @style.Style,
) -> @strip.Strip {
  let pad = @strip.Strip::blank(self.cell_padding, cell_style)
  let body = align_line(text, width, align, cell_style)
  @strip.Strip::join([pad, body, pad])
}

///|
fn DataTable::col_at(self : DataTable, x : Int32) -> Int32 {
  let labels = self.label_width()
  if self.labels_shown() && x < labels + 2 * self.cell_padding {
    return -1
  }
  let mut at = if self.labels_shown() {
    x - labels - 2 * self.cell_padding
  } else {
    x
  }
  at = at + self.offset_x
  let count = self.columns.length()
  for i in 0..<count {
    let span = self.column_width(i) + 2 * self.cell_padding
    if at < span {
      return i
    }
    at = at - span
  }
  count - 1
}
