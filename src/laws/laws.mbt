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
