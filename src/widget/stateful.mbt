// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// What a list knows and the caller keeps: which row is chosen and how far
/// the view has been scrolled. A widget that takes one is drawn from it and
/// moves it, so two widgets can share a choice and a caller can set either
/// without asking the widget.
#derive(Eq, Debug)
pub(all) struct ListState {
  mut selected : Int32
  mut offset : Int32
  mut seen : Int32
  mut followed : Bool
}

///|
pub fn ListState::new(selected~ : Int32 = -1, offset~ : Int32 = 0) -> ListState {
  { selected, offset, seen: 0, followed: false, }
}

///|
/// The row chosen, or -1 when none is.
pub fn ListState::selected(self : ListState) -> Int32 {
  self.selected
}

///|
pub fn ListState::offset(self : ListState) -> Int32 {
  self.offset
}

///|
/// How many rows the view last showed.
pub fn ListState::seen(self : ListState) -> Int32 {
  self.seen
}

///|
pub fn ListState::is_set(self : ListState) -> Bool {
  self.selected >= 0
}

///|
pub fn ListState::clear(self : ListState) -> Unit {
  self.selected = -1
}

///|
/// Choose a row, held to the ones there are.
pub fn ListState::select(
  self : ListState,
  index : Int32,
  count : Int32,
) -> Bool {
  let next = if count <= 0 { -1 } else { constrain(index, 0, count - 1) }
  if next == self.selected {
    return false
  }
  self.selected = next
  self.followed = true
  true
}

///|
/// Move the choice by `by` rows, held to the ones there are.
pub fn ListState::move_by(self : ListState, by : Int32, count : Int32) -> Bool {
  if count <= 0 {
    return false
  }
  let from = if self.selected < 0 {
    if by > 0 {
      -1
    } else {
      count
    }
  } else {
    self.selected
  }
  self.select(from + by, count)
}

///|
/// Scroll the view without touching the choice, which is what a wheel does.
pub fn ListState::scroll_by(
  self : ListState,
  dy : Int32,
  count : Int32,
) -> Bool {
  let most = max_offset(count, self.seen)
  let next = constrain(self.offset + dy, 0, most)
  if next == self.offset {
    return false
  }
  self.offset = next
  self.followed = false
  true
}

///|
/// Bring the choice back into view, but only once for each move of it: a view
/// the wheel put somewhere else is left where it is.
pub fn ListState::follow(self : ListState, rows : Int32, count : Int32) -> Unit {
  self.seen = if rows < 0 { 0 } else { rows }
  self.offset = constrain(self.offset, 0, max_offset(count, self.seen))
  if !self.followed || self.selected < 0 || self.seen <= 0 {
    self.followed = false
    return
  }
  if self.selected < self.offset {
    self.offset = self.selected
  } else if self.selected >= self.offset + self.seen {
    self.offset = self.selected - self.seen + 1
  }
  self.followed = false
}

///|
/// What a table knows and the caller keeps: the cell it is on, and how far
/// the rows have been scrolled.
#derive(Eq, Debug)
pub(all) struct TableState {
  mut row : Int32
  mut column : Int32
  mut offset : Int32
  mut seen : Int32
  mut followed : Bool
}

///|
pub fn TableState::new(
  row~ : Int32 = -1,
  column~ : Int32 = -1,
  offset~ : Int32 = 0,
) -> TableState {
  { row, column, offset, seen: 0, followed: false, }
}

///|
pub fn TableState::row(self : TableState) -> Int32 {
  self.row
}

///|
pub fn TableState::column(self : TableState) -> Int32 {
  self.column
}

///|
pub fn TableState::offset(self : TableState) -> Int32 {
  self.offset
}

///|
pub fn TableState::is_set(self : TableState) -> Bool {
  self.row >= 0 && self.column >= 0
}

///|
pub fn TableState::clear(self : TableState) -> Unit {
  self.row = -1
  self.column = -1
}

///|
/// Go to a cell, held to the ones there are.
pub fn TableState::select(
  self : TableState,
  row : Int32,
  column : Int32,
  rows : Int32,
  columns : Int32,
) -> Bool {
  let next_row = if rows <= 0 { -1 } else { constrain(row, 0, rows - 1) }
  let next_column = if columns <= 0 {
    -1
  } else {
    constrain(column, 0, columns - 1)
  }
  if next_row == self.row && next_column == self.column {
    return false
  }
  self.row = next_row
  self.column = next_column
  self.followed = true
  true
}

///|
pub fn TableState::move_by(
  self : TableState,
  dy : Int32,
  dx : Int32,
  rows : Int32,
  columns : Int32,
) -> Bool {
  if rows <= 0 || columns <= 0 {
    return false
  }
  let from_row = if self.row < 0 {
    if dy > 0 {
      -1
    } else {
      rows
    }
  } else {
    self.row
  }
  let from_column = if self.column < 0 { 0 } else { self.column }
  self.select(from_row + dy, from_column + dx, rows, columns)
}

///|
pub fn TableState::scroll_by(
  self : TableState,
  dy : Int32,
  rows : Int32,
) -> Bool {
  let most = max_offset(rows, self.seen)
  let next = constrain(self.offset + dy, 0, most)
  if next == self.offset {
    return false
  }
  self.offset = next
  self.followed = false
  true
}

///|
pub fn TableState::follow(
  self : TableState,
  seen : Int32,
  rows : Int32,
) -> Unit {
  self.seen = if seen < 0 { 0 } else { seen }
  self.offset = constrain(self.offset, 0, max_offset(rows, self.seen))
  if !self.followed || self.row < 0 || self.seen <= 0 {
    self.followed = false
    return
  }
  if self.row < self.offset {
    self.offset = self.row
  } else if self.row >= self.offset + self.seen {
    self.offset = self.row - self.seen + 1
  }
  self.followed = false
}
