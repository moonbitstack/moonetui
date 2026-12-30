// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
pub(all) enum CursorType {
  Cell
  Row
  Column
  None
}

///|
pub extend CursorType with Debug::{to_repr}

///|
pub extend CursorType with Eq::{not_equal, equal}

///|
#derive(Eq, Debug)
pub(all) struct Column {
  label : String
  width : Int32
  align : Align
}

///|
pub extend Column with Debug::{to_repr}

///|
pub extend Column with Eq::{not_equal, equal}

///|
pub fn Column::new(
  label : String,
  width~ : Int32 = 0,
  align~ : Align = Left,
) -> Column {
  { label, width, align, }
}

///|
#derive(Eq, Debug)
pub(all) struct Row {
  label : String
  cells : Array[String]
}

///|
pub extend Row with Debug::{to_repr}

///|
pub extend Row with Eq::{not_equal, equal}

///|
pub fn Row::new(cells : Array[String], label~ : String = "") -> Row {
  { label, cells, }
}

///|
#derive(Eq, Debug)
pub struct DataTable {
  mut columns : Array[Column]
  mut rows : Array[Row]
  mut cursor_row : Int32
  mut cursor_col : Int32
  cursor_type : CursorType
  show_cursor : Bool
  zebra : Bool
  show_header : Bool
  show_row_labels : Bool
  cell_padding : Int32
  mut hover_row : Int32
  mut hover_col : Int32
  mut offset_x : Int32
  mut offset_y : Int32
  mut seen : Int32
  mut focused : Bool
  header_style : @style.Style
  cursor_style : @style.Style
  hover_style : @style.Style
  odd_style : @style.Style
  even_style : @style.Style
  label_style : @style.Style
  style : @style.Style
}

///|
pub extend DataTable with Debug::{to_repr}

///|
pub extend DataTable with Eq::{not_equal, equal}

///|
pub fn DataTable::new(
  show_header~ : Bool = true,
  show_row_labels~ : Bool = true,
  zebra~ : Bool = false,
  cursor_type~ : CursorType = Cell,
  cell_padding~ : Int32 = 1,
  header_style~ : @style.Style = @style.Style::new(bold=true),
  cursor_style~ : @style.Style = @style.Style::new(reverse=true),
  hover_style~ : @style.Style = @style.Style::new(bold=true),
  odd_style~ : @style.Style = @style.Style::new(),
  even_style~ : @style.Style = @style.Style::new(bg=@style.bright_black),
  label_style~ : @style.Style = @style.Style::new(dim=true),
  style~ : @style.Style = @style.Style::new(),
) -> DataTable {
  {
    columns: [],
    rows: [],
    cursor_row: 0,
    cursor_col: 0,
    cursor_type,
    show_cursor: true,
    zebra,
    show_header,
    show_row_labels,
    cell_padding,
    hover_row: -1,
    hover_col: -1,
    offset_x: 0,
    offset_y: 0,
    seen: 0,
    focused: false,
    header_style,
    cursor_style,
    hover_style,
    odd_style,
    even_style,
    label_style,
    style,
  }
}

///|
pub fn DataTable::add_column(
  self : DataTable,
  label : String,
  width~ : Int32 = 0,
  align~ : Align = Left,
) -> Int32 {
  let index = self.columns.length()
  self.columns.push(Column::new(label, width~, align~))
  index
}

///|
pub fn DataTable::add_row(
  self : DataTable,
  cells : Array[String],
  label~ : String = "",
) -> Int32 {
  let index = self.rows.length()
  self.rows.push(Row::new(cells, label~))
  index
}

///|
pub fn DataTable::clear_rows(self : DataTable) -> Unit {
  self.rows = []
  self.cursor_row = 0
  self.cursor_col = 0
  self.hover_row = -1
  self.hover_col = -1
  self.offset_x = 0
  self.offset_y = 0
}

///|
pub fn DataTable::clear(self : DataTable) -> Unit {
  self.clear_rows()
  self.columns = []
}

///|
pub fn DataTable::row_count(self : DataTable) -> Int32 {
  self.rows.length()
}

///|
pub fn DataTable::column_count(self : DataTable) -> Int32 {
  self.columns.length()
}

///|
pub fn DataTable::cell(self : DataTable, row : Int32, col : Int32) -> String {
  if row < 0 || row >= self.rows.length() {
    return ""
  }
  if col < 0 || col >= self.rows[row].cells.length() {
    return ""
  }
  self.rows[row].cells[col]
}

///|
pub fn DataTable::set_cell(
  self : DataTable,
  row : Int32,
  col : Int32,
  value : String,
) -> Unit {
  if row < 0 || row >= self.rows.length() {
    return
  }
  if col < 0 || col >= self.rows[row].cells.length() {
    return
  }
  self.rows[row].cells[col] = value
}

///|
/// Cells that both read as numbers compare as numbers, the rest as text.
fn cell_order(a : String, b : String) -> Int32 {
  match (number(a), number(b)) {
    (Some(x), Some(y)) => x.compare(y)
    _ => text_order(a, b)
  }
}
