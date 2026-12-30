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
/// Apply a partial override patch onto a `TuiConfig` using `@moonknob.Merge`,
/// clamping numeric limits.
pub fn TuiConfig::apply(self : TuiConfig, patch : TuiPatch) -> TuiConfig {
  let merge = @moonknob.Merge::new(@moonknob.Wins::Extra)
  let limits : Limits = {
    max_fps: clamp_limit(
      merge.pick("max_fps", self.limits.max_fps, patch.max_fps),
      1,
      240,
    ),
    max_history: clamp_limit(
      merge.pick("max_history", self.limits.max_history, patch.max_history),
      1,
      1000000,
    ),
    scroll_step: clamp_limit(
      merge.pick("scroll_step", self.limits.scroll_step, patch.scroll_step),
      1,
      64,
    ),
    dim_factor: clamp_limit(
      merge.pick("dim_factor", self.limits.dim_factor, patch.dim_factor),
      0,
      100,
    ),
  }
  {
    depth: merge.pick("depth", self.depth, patch.depth),
    limits,
    osc8: merge.pick("osc8", self.osc8, patch.osc8),
    sync_output: merge.pick("sync_output", self.sync_output, patch.sync_output),
  }
}

///|
fn[V : Eq + @debug.Debug] pick_layered(
  merge : @moonknob.Merge,
  prov : @moonknob.Provenance,
  key : String,
  preset : V,
  config : V?,
  flat : V?,
  config_origin : @moonknob.Origin,
  flat_origin : @moonknob.Origin,
) -> V {
  let mid_origin = match config {
    Some(_) => config_origin
    None => @moonknob.Origin::Preset
  }
  let mid = merge.pick_traced(
    prov,
    key,
    preset,
    @moonknob.Origin::Preset,
    config,
    config_origin,
  )
  merge.pick_traced(prov, key, mid, mid_origin, flat, flat_origin)
}

///|
/// Merge three configuration layers with precedence `preset < config < flat`
/// and return the `@moonknob.Provenance` trace for each resolved key.
pub fn resolve_config_traced(
  preset : TuiConfig,
  config : TuiPatch,
  flat : TuiPatch,
) -> (TuiConfig, @moonknob.Provenance) {
  let prov = @moonknob.Provenance::new()
  let merge = @moonknob.Merge::new(@moonknob.Wins::Extra)
  let config_origin = @moonknob.Origin::Record("config")
  let flat_origin = @moonknob.Origin::here_flat("flat")
  let limits : Limits = {
    max_fps: clamp_limit(
      pick_layered(
        merge,
        prov,
        "max_fps",
        preset.limits.max_fps,
        config.max_fps,
        flat.max_fps,
        config_origin,
        flat_origin,
      ),
      1,
      240,
    ),
    max_history: clamp_limit(
      pick_layered(
        merge,
        prov,
        "max_history",
        preset.limits.max_history,
        config.max_history,
        flat.max_history,
        config_origin,
        flat_origin,
      ),
      1,
      1000000,
    ),
    scroll_step: clamp_limit(
      pick_layered(
        merge,
        prov,
        "scroll_step",
        preset.limits.scroll_step,
        config.scroll_step,
        flat.scroll_step,
        config_origin,
        flat_origin,
      ),
      1,
      64,
    ),
    dim_factor: clamp_limit(
      pick_layered(
        merge,
        prov,
        "dim_factor",
        preset.limits.dim_factor,
        config.dim_factor,
        flat.dim_factor,
        config_origin,
        flat_origin,
      ),
      0,
      100,
    ),
  }
  let resolved : TuiConfig = {
    depth: pick_layered(
      merge,
      prov,
      "depth",
      preset.depth,
      config.depth,
      flat.depth,
      config_origin,
      flat_origin,
    ),
    limits,
    osc8: pick_layered(
      merge,
      prov,
      "osc8",
      preset.osc8,
      config.osc8,
      flat.osc8,
      config_origin,
      flat_origin,
    ),
    sync_output: pick_layered(
      merge,
      prov,
      "sync_output",
      preset.sync_output,
      config.sync_output,
      flat.sync_output,
      config_origin,
      flat_origin,
    ),
  }
  (resolved, prov)
}

///|
/// Merge three configuration layers with precedence `preset < config < flat`.
pub fn resolve_config(
  preset : TuiConfig,
  config : TuiPatch,
  flat : TuiPatch,
) -> TuiConfig {
  resolve_config_traced(preset, config, flat).0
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
