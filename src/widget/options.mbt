// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub impl Widget for OptionList with fn focusable(_self) {
  true
}

///|
fn OptionList::move_highlight(
  self : OptionList,
  index : Int32,
  ctx : Ctx,
) -> Unit {
  if index < 0 || index >= self.options.length() {
    return
  }
  if index == self.highlighted {
    return
  }
  self.highlighted = index
  self.follow = true
  if !self.options[index].disabled {
    ctx.emit(Highlighted(id=ctx.id, index~))
  }
  ctx.repaint()
}

///|
fn OptionList::first(self : OptionList) -> Unit {
  self.highlighted = find_first_enabled(self.options)
}

///|
fn OptionList::page(self : OptionList, direction : Int32) -> Int32 {
  let count = self.options.length()
  if count == 0 {
    return -1
  }
  let step = if self.seen > 1 { self.seen - 1 } else { 1 }
  let target = self.highlighted() + direction * step
  let clamped = clamp(target, 0, count - 1)
  let ahead = find_next_enabled_no_wrap(self.options, clamped, direction)
  if ahead >= 0 {
    ahead
  } else {
    find_next_enabled_no_wrap(self.options, clamped, -direction)
  }
}

///|
fn OptionList::row_map(self : OptionList, row : Int32) -> (Int32, Int32)? {
  if row < 0 {
    return None
  }
  let count = self.options.length()
  let last = count - 1
  let mut y = 0
  for i in 0..<count {
    if y == row {
      return Some((i, 0))
    }
    y = y + 1
    if self.options[i].divider && i != last {
      if y == row {
        return Some((i, 1))
      }
      y = y + 1
    }
  }
  None
}

///|
fn OptionList::total_rows(self : OptionList) -> Int32 {
  let count = self.options.length()
  if count == 0 {
    return 0
  }
  let mut rows = 0
  for i in 0..<count {
    rows = rows + 1
    if self.options[i].divider && i != count - 1 {
      rows = rows + 1
    }
  }
  rows
}

///|
/// Bring the highlight into view after it moves; otherwise leave the view
/// where the wheel put it, only kept within the options.
fn OptionList::scroll_to_fit(self : OptionList, height : Int32) -> Unit {
  self.seen = height
  let count = self.options.length()
  if self.follow && self.highlighted >= 0 && count > 0 {
    let at = clamp(self.highlighted, 0, count - 1)
    let top = self.line_of(at)
    let bottom = top + self.height_of(at) - 1
    if top < self.offset {
      self.offset = top
    } else if height > 0 && bottom >= self.offset + height {
      self.offset = bottom - height + 1
    }
    self.follow = false
  }
  let max = self.total_rows() - height
  self.offset = clamp(self.offset, 0, if max < 0 { 0 } else { max })
}

///|
fn OptionList::line_of(self : OptionList, index : Int32) -> Int32 {
  let mut y = 0
  for i in 0..<index {
    y = y + 1
    if self.options[i].divider && i != self.options.length() - 1 {
      y = y + 1
    }
  }
  y
}

///|
fn OptionList::height_of(self : OptionList, index : Int32) -> Int32 {
  if self.options[index].divider && index != self.options.length() - 1 {
    2
  } else {
    1
  }
}

///|
fn find_next_enabled(
  options : Array[Choice],
  anchor : Int32,
  direction : Int32,
) -> Int32 {
  let count = options.length()
  if count == 0 {
    return -1
  }
  let mut probe = anchor + direction
  let mut steps = 0
  while steps < count {
    if probe < 0 {
      probe = count - 1
    } else if probe >= count {
      probe = 0
    }
    if !options[probe].disabled {
      return probe
    }
    probe = probe + direction
    steps = steps + 1
  }
  -1
}

///|
fn find_next_enabled_no_wrap(
  options : Array[Choice],
  anchor : Int32,
  direction : Int32,
) -> Int32 {
  let count = options.length()
  let mut probe = anchor
  while probe >= 0 && probe < count {
    if !options[probe].disabled {
      return probe
    }
    probe = probe + direction
  }
  -1
}

///|
fn find_first_enabled(options : Array[Choice]) -> Int32 {
  find_next_enabled_no_wrap(options, 0, 1)
}

///|
fn find_last_enabled(options : Array[Choice]) -> Int32 {
  find_next_enabled_no_wrap(options, options.length() - 1, -1)
}

///|
pub extend Choice with Debug::{to_repr}

///|
pub extend Choice with Eq::{not_equal, equal}

///|
pub extend OptionList with Debug::{to_repr}

///|
pub extend OptionList with Eq::{not_equal, equal}

///|
pub extend OptionList with Widget::{focusable, handle, hint, render_line}
