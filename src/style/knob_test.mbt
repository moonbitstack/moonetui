// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "resolve_config merges preset < config < flat and clamps limits" {
  let preset = @style.TuiConfig::default()
  let cfg : @style.TuiPatch = {
    ..@style.TuiPatch::empty(),
    depth: Some(@style.Ansi256),
    max_fps: Some(30),
    max_history: Some(5000),
    osc8: Some(false),
  }
  let flat : @style.TuiPatch = {
    ..@style.TuiPatch::empty(),
    depth: Some(@style.Ansi16),
    max_fps: Some(999),
    dim_factor: Some(120),
  }
  let merged = @style.resolve_config(preset, cfg, flat)
  assert_eq(merged.depth, @style.Ansi16)
  assert_eq(merged.limits.max_fps, 240)
  assert_eq(merged.limits.max_history, 5000)
  assert_eq(merged.limits.dim_factor, 100)
  assert_eq(merged.osc8, false)
  assert_eq(merged.sync_output, true)
}

///|
test "Colour::dim and Style::dim_by darken RGB toward black" {
  let bright = @style.Colour::rgb(200, 100, 50)
  let dimmed = bright.dim(factor=50)
  match dimmed.to_rgb() {
    Some((r, g, b)) => {
      assert_true(r < 200)
      assert_true(g < 100)
      assert_true(b < 50)
    }
    None => assert_true(false)
  }
  let st = @style.Style::new(fg=bright, bg=@style.white).dim_by(factor=40)
  assert_eq(st.attrs.dim, true)
}
