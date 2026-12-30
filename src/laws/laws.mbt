// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub fn clamp_cell_coord(
  coord : Int32,
  limit : Int32,
) -> Int32 where {
  proof_require: limit >= 1,
  proof_ensure: result => result >= 0 && result < limit,
} {
  if coord < 0 {
    0
  } else if coord >= limit {
    limit - 1
  } else {
    coord
  }
}

///|
pub fn wrap_focus_index(
  idx : Int32,
  delta : Int32,
  count : Int32,
) -> Int32 where {
  proof_require: idx >= 0 &&
  idx < count &&
  delta >= -1 &&
  delta <= 1 &&
  count >= 1,
  proof_ensure: result => result >= 0 && result < count,
} {
  let next = idx + delta
  if next < 0 {
    count - 1
  } else if next >= count {
    0
  } else {
    next
  }
}

///|
pub fn safe_terminal_dim(
  dim : Int32,
) -> Int32 where {
  proof_ensure: result => result >= 1 && result <= 4096,
} {
  if dim < 1 {
    1
  } else if dim > 4096 {
    4096
  } else {
    dim
  }
}

///|
pub fn scroll_view_offset(
  offset : Int32,
  max_offset : Int32,
) -> Int32 where {
  proof_require: max_offset >= 0,
  proof_ensure: result => result >= 0 && result <= max_offset,
} {
  if offset < 0 {
    0
  } else if offset > max_offset {
    max_offset
  } else {
    offset
  }
}

///|
pub fn wide_char_fits(
  col : Int32,
  width : Int32,
  cols : Int32,
) -> Bool where {
  proof_require: cols >= 0 &&
  width >= 1 &&
  width <= 2 &&
  col >= 0 &&
  col <= 4096,
  proof_ensure: result => !result || col + width <= cols,
} {
  col + width <= cols
}

///|
pub fn wide_continuation_col(
  col : Int32,
  cols : Int32,
) -> Int32 where {
  proof_require: cols >= 2 && col >= 0 && col < cols - 1,
  proof_ensure: result => result == col + 1 && result >= 1 && result < cols,
} {
  col + 1
}

///|
pub fn frac_remainder(
  total : Int32,
  allocated : Int32,
) -> Int32 where {
  proof_require: total >= 0 && allocated >= 0 && allocated <= total,
  proof_ensure: result => result >= 0 && allocated + result == total,
} {
  total - allocated
}

///|
pub fn virtual_window_start(
  offset : Int32,
  visible : Int32,
  total : Int32,
) -> Int32 where {
  proof_require: visible >= 0 && total >= 0 && offset >= 0,
  proof_ensure: result => result >= 0 && result <= total,
} {
  if visible >= total {
    0
  } else {
    let max_start = total - visible
    if offset > max_start {
      max_start
    } else {
      offset
    }
  }
}

///|
pub fn virtual_window_end(
  start : Int32,
  visible : Int32,
  total : Int32,
) -> Int32 where {
  proof_require: start >= 0 &&
  start <= total &&
  visible >= 0 &&
  total >= 0 &&
  total <= 1000000 &&
  visible <= 4096,
  proof_ensure: result => {
    result >= start && result <= total && result - start <= visible
  },
} {
  let rem = total - start
  if rem < visible {
    start + rem
  } else {
    start + visible
  }
}

///|
pub fn region_clip_len(
  start : Int32,
  len : Int32,
  limit : Int32,
) -> Int32 where {
  proof_require: start >= 0 &&
  len >= 0 &&
  limit >= 0 &&
  start <= 4096 &&
  len <= 4096,
  proof_ensure: result => result >= 0 && result <= len && result <= limit,
} {
  if start >= limit {
    0
  } else {
    let avail = limit - start
    if len < avail {
      len
    } else {
      avail
    }
  }
}

///|
pub fn strip_crop_len(
  cell_len : Int32,
  start : Int32,
  stop : Int32,
) -> Int32 where {
  proof_require: cell_len >= 0 && cell_len <= 4096,
  proof_ensure: result => result >= 0 && result <= cell_len,
} {
  let lo = if start < 0 {
    0
  } else if start > cell_len {
    cell_len
  } else {
    start
  }
  let hi = if stop < lo {
    lo
  } else if stop > cell_len {
    cell_len
  } else {
    stop
  }
  hi - lo
}

///|
pub fn cursor_scroll_top(
  cursor : Int32,
  top : Int32,
  height : Int32,
) -> Int32 where {
  proof_require: cursor >= 0 &&
  top >= 0 &&
  height >= 1 &&
  cursor <= 100000 &&
  top <= 100000 &&
  height <= 4096,
  proof_ensure: result => {
    result >= 0 && result <= cursor && cursor < result + height
  },
} {
  if cursor < top {
    cursor
  } else if cursor >= top + height {
    cursor - height + 1
  } else {
    top
  }
}

///|
pub fn tab_index_clamp(
  active : Int32,
  count : Int32,
) -> Int32 where {
  proof_require: count >= 1,
  proof_ensure: result => result >= 0 && result < count,
} {
  if active < 0 {
    0
  } else if active >= count {
    count - 1
  } else {
    active
  }
}
