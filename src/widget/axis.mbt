// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn Chart::mark(
  _self : Chart,
  rows : Array[Array[(String, @style.Style)?]],
  row : Int32,
  column : Int32,
  glyph : String,
  mark_style : @style.Style,
) -> Unit {
  if row < 0 || row >= rows.length() {
    return
  }
  if column < 0 || column >= rows[row].length() {
    return
  }
  rows[row][column] = Some((glyph, mark_style))
}

///|
/// Which column a value on the horizontal axis falls in. With no bounds of
/// its own, the points are spread evenly across.
fn Chart::column_of(self : Chart, value : Double, width : Int32) -> Int32 {
  if width <= 1 {
    return 0
  }
  let span = self.x.bounds.span()
  if span <= 0.0 {
    return 0
  }
  let part = (value - self.x.bounds.low) / span
  let at = (part * (width - 1).to_double()).to_int()
  if at < 0 {
    0
  } else if at > width - 1 {
    width - 1
  } else {
    at
  }
}

///|
/// Which row a value on the vertical axis falls in, counting from the top.
fn Chart::row_of(
  _self : Chart,
  value : Double,
  bounds : Bounds,
  height : Int32,
) -> Int32 {
  if height <= 1 {
    return 0
  }
  let span = bounds.span()
  let part = if span > 0.0 { (bounds.high - value) / span } else { 0.0 }
  let at = (part * (height - 1).to_double()).to_int()
  if at < 0 {
    0
  } else if at > height - 1 {
    height - 1
  } else {
    at
  }
}

///|
/// The columns the vertical axis keeps for its own words.
fn Chart::gutter(self : Chart) -> Int32 {
  let mut widest = 0
  for label in self.y.labels {
    let cells = @strip.str_cells(label)
    if cells > widest {
      widest = cells
    }
  }
  for index in [0, 1, 2] {
    let cells = @strip.str_cells(self.y_label(index, 3))
    if cells > widest {
      widest = cells
    }
  }
  if y_title_of(self.y).length() > 0 {
    widest = widest + 1
  }
  if widest == 0 {
    0
  } else {
    widest + 1
  }
}

///|
/// How many rows the horizontal axis takes under the plot: its labels, and
/// its title if it has one.
fn Chart::x_foot(self : Chart) -> Int32 {
  let mut rows = if self.x.labels.length() > 0 { 1 } else { 0 }
  if self.x.title.length() > 0 {
    rows = rows + 1
  }
  rows
}

///|
fn Chart::y_mark(self : Chart, at : Int32, height : Int32) -> String {
  let labels = self.y.labels
  if labels.length() == 0 {
    return self.y_label(at, height)
  }
  let place = if height > 1 {
    (labels.length() - 1) * (height - 1 - at) / (height - 1)
  } else {
    0
  }
  labels[constrain(place, 0, labels.length() - 1)]
}

///|
/// A number for a row when the axis has no words of its own.
fn Chart::y_label(self : Chart, at : Int32, height : Int32) -> String {
  let bounds = self.bounds()
  let part = if height > 1 {
    (height - 1 - at).to_double() / (height - 1).to_double()
  } else {
    1.0
  }
  let value = bounds.low + (bounds.high - bounds.low) * part
  trim_double(value)
}

///|
fn Chart::foot_line(
  self : Chart,
  at : Int32,
  width : Int32,
  size : @geom.Size,
  gutter~ : Int32,
) -> @strip.Strip {
  let word_row = if self.x.labels.length() > 0 { 1 } else { 0 }
  if at == 0 && self.x.labels.length() > 0 {
    let labels = self.x.labels
    let segs : Array[@strip.Strip] = [@strip.Strip::blank(gutter, self.style)]
    let count = labels.length()
    let mut at = 0
    for k in 0..<count {
      let tick = if count > 1 && width > 1 {
        k * (width - 1) / (count - 1)
      } else {
        0
      }
      let text = clip_to(labels[k], width)
      let cells = @strip.str_cells(text)
      let start = if tick + cells > width {
        at_least_zero(width - cells)
      } else {
        tick
      }
      if start > at {
        segs.push(@strip.Strip::blank(start - at, self.style))
      } else {
        segs.push(@strip.Strip::blank(at_least_zero(start - at), self.style))
      }
      segs.push(@strip.Strip::of(text, self.label_style))
      at = start + cells
    }
    segs.push(@strip.Strip::blank(at_least_zero(width - at), self.style))
    return @strip.Strip::join(segs).pad_to(size.width, self.style)
  }
  if self.x.title.length() > 0 && at == word_row {
    return align_line(self.x.title, size.width, Centre, self.label_style)
  }
  @strip.Strip::blank(size.width, self.style)
}

///|
fn Chart::legend_line(self : Chart, size : @geom.Size) -> @strip.Strip {
  let segs : Array[@strip.Strip] = []
  for dataset in self.datasets {
    segs.push(@strip.Strip::of(dataset.kind.marker() + " ", dataset.style))
    segs.push(@strip.Strip::of(dataset.name + " ", self.style))
  }
  @strip.Strip::join(segs).pad_to(size.width, self.style)
}

///|
fn y_title_of(axis : Axis) -> String {
  axis.title
}

///|
/// A number with no more than one decimal, and none when it is a whole one.
fn trim_double(value : Double) -> String {
  let whole = value.to_int()
  if value < 0.0 {
    return whole.to_string()
  }
  let tenths = ((value - whole.to_double()) * 10.0).to_int()
  if tenths == 0 {
    return whole.to_string()
  }
  whole.to_string() + "." + tenths.to_string()
}

///|
pub extend Axis with Debug::{to_repr}

///|
pub extend Axis with Eq::{not_equal, equal}

///|
pub extend Bounds with Debug::{to_repr}

///|
pub extend Bounds with Eq::{not_equal, equal}

///|
pub extend Dataset with Debug::{to_repr}

///|
pub extend Dataset with Eq::{not_equal, equal}

///|
pub extend GraphKind with Debug::{to_repr}

///|
pub extend GraphKind with Eq::{not_equal, equal}

///|
pub extend Chart with Widget::{focusable, handle, hint, render_line}
