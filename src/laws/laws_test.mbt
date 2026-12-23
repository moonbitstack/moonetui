// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "moonetui law invariants" {
  assert_eq(@laws.clamp_cell_coord(-1, 10), 0)
  assert_eq(@laws.clamp_cell_coord(12, 10), 9)
  assert_eq(@laws.wrap_focus_index(0, -1, 4), 3)
  assert_eq(@laws.wrap_focus_index(3, 1, 4), 0)
  assert_eq(@laws.safe_terminal_dim(0), 1)
  assert_eq(@laws.safe_terminal_dim(9000), 4096)
  assert_eq(@laws.scroll_view_offset(50, 20), 20)
}
