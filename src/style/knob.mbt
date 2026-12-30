// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Runtime limits for terminal rendering and scrollback buffers.
#derive(Eq, Debug)
pub(all) struct Limits {
  max_fps : Int32
  max_history : Int32
  scroll_step : Int32
  dim_factor : Int32
}

///|
pub fn Limits::default() -> Limits {
  { max_fps: 60, max_history: 1000, scroll_step: 3, dim_factor: 45, }
}

///|
/// Resolved terminal UI configuration after three-layer merge.
#derive(Eq, Debug)
pub(all) struct TuiConfig {
  depth : ColorDepth
  limits : Limits
  osc8 : Bool
  sync_output : Bool
}

///|
pub fn TuiConfig::default() -> TuiConfig {
  {
    depth: TrueColor,
    limits: Limits::default(),
    osc8: true,
    sync_output: true,
  }
}

///|
/// Partial override layer for `TuiConfig`.
#derive(Eq, Debug)
pub(all) struct TuiPatch {
  depth : ColorDepth?
  max_fps : Int32?
  max_history : Int32?
  scroll_step : Int32?
  dim_factor : Int32?
  osc8 : Bool?
  sync_output : Bool?
}

///|
pub fn TuiPatch::empty() -> TuiPatch {
  {
    depth: None,
    max_fps: None,
    max_history: None,
    scroll_step: None,
    dim_factor: None,
    osc8: None,
    sync_output: None,
  }
}

///|
fn clamp_limit(value : Int32, low : Int32, high : Int32) -> Int32 {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
/// Apply a partial override patch onto a `TuiConfig`, clamping numeric limits.
pub fn TuiConfig::apply(self : TuiConfig, patch : TuiPatch) -> TuiConfig {
  let limits : Limits = {
    max_fps: match patch.max_fps {
      Some(v) => clamp_limit(v, 1, 240)
      None => self.limits.max_fps
    },
    max_history: match patch.max_history {
      Some(v) => clamp_limit(v, 1, 1000000)
      None => self.limits.max_history
    },
    scroll_step: match patch.scroll_step {
      Some(v) => clamp_limit(v, 1, 64)
      None => self.limits.scroll_step
    },
    dim_factor: match patch.dim_factor {
      Some(v) => clamp_limit(v, 0, 100)
      None => self.limits.dim_factor
    },
  }
  {
    depth: patch.depth.unwrap_or(self.depth),
    limits,
    osc8: patch.osc8.unwrap_or(self.osc8),
    sync_output: patch.sync_output.unwrap_or(self.sync_output),
  }
}

///|
/// Merge three configuration layers with precedence `preset < config < flat`.
pub fn resolve_config(
  preset : TuiConfig,
  config : TuiPatch,
  flat : TuiPatch,
) -> TuiConfig {
  preset.apply(config).apply(flat)
}

///|
/// Dim a `Colour` toward black by `factor` (0..=100).
pub fn Colour::dim(self : Colour, factor~ : Int32 = 45) -> Colour {
  self.blend(black, clamp_limit(factor, 0, 100))
}

///|
/// Dim foreground and background colours of a `Style` toward black.
pub fn Style::dim_by(self : Style, factor~ : Int32 = 45) -> Style {
  {
    fg: self.fg.dim(factor~),
    bg: self.bg.dim(factor~),
    attrs: { ..self.attrs, dim: true, },
  }
}

///|
pub extend Limits with Debug::{to_repr}

///|
pub extend Limits with Eq::{equal, not_equal}

///|
pub extend TuiConfig with Debug::{to_repr}

///|
pub extend TuiConfig with Eq::{equal, not_equal}

///|
pub extend TuiPatch with Debug::{to_repr}

///|
pub extend TuiPatch with Eq::{equal, not_equal}
