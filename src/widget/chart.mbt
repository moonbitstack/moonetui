// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// The stretch of values an axis covers. A `high` no greater than `low` is
/// taken from the data instead.
#derive(Eq, Debug)
pub(all) struct Bounds {
  low : Double
  high : Double
}

///|
pub fn Bounds::new(low~ : Double = 0.0, high~ : Double = 0.0) -> Bounds {
  { low, high, }
}

///|
pub fn Bounds::span(self : Bounds) -> Double {
  if self.high > self.low {
    self.high - self.low
  } else {
    0.0
  }
}

///|
/// One side of a plot: the words along it and the stretch they cover.
#derive(Eq, Debug)
pub(all) struct Axis {
  title : String
  labels : Array[String]
  bounds : Bounds
  style : @style.Style
}

///|
pub fn Axis::new(
  labels~ : Array[String] = [],
  bounds~ : Bounds = Bounds::new(),
  title~ : String = "",
  style~ : @style.Style = @style.Style::new(dim=true),
) -> Axis {
  { title, labels, bounds, style, }
}

///|
/// How a series is drawn: joined from point to point, or as the points
/// themselves.
#derive(Eq, Debug)
pub(all) enum GraphKind {
  Line
  Scatter
}

///|
pub fn GraphKind::marker(self : GraphKind) -> String {
  match self {
    Line => "•"
    Scatter => "▪"
  }
}

///|
/// One series of points, named and drawn in its own colour.
#derive(Eq, Debug)
pub(all) struct Dataset {
  name : String
  kind : GraphKind
  points : Array[(Double, Double)]
  style : @style.Style
}

///|
pub fn Dataset::new(
  name : String,
  points : Array[(Double, Double)],
  kind~ : GraphKind = Line,
  style~ : @style.Style = @style.Style::new(),
) -> Dataset {
  { name, kind, points, style, }
}

///|
/// Points on two axes, one or more series of them, and a legend: a plot that
/// fits whatever box it is given.
///
/// A series drawn as a line is joined across the columns between its points;
/// one drawn as scatter keeps to the points themselves.
pub struct Chart {
  mut datasets : Array[Dataset]
  mut x : Axis
  mut y : Axis
  legend : Bool
  style : @style.Style
  axis_style : @style.Style
  label_style : @style.Style
}

///|
pub fn Chart::new(
  datasets~ : Array[Dataset] = [],
  x~ : Axis = Axis::new(),
  y~ : Axis = Axis::new(),
  legend~ : Bool = true,
  style~ : @style.Style = @style.default,
  axis_style~ : @style.Style = @style.default,
  label_style~ : @style.Style = @style.Style::new(dim=true),
) -> Chart {
  { datasets, x, y, legend, style, axis_style, label_style, }
}

///|
pub fn Chart::set_datasets(self : Chart, datasets : Array[Dataset]) -> Unit {
  self.datasets = datasets
}

///|
pub fn Chart::set_x(self : Chart, axis : Axis) -> Unit {
  self.x = axis
}

///|
pub fn Chart::set_y(self : Chart, axis : Axis) -> Unit {
  self.y = axis
}

///|
pub fn Chart::datasets(self : Chart) -> Array[Dataset] {
  self.datasets
}

///|
/// The stretch the vertical axis covers: what it was given, or what the data
/// spans with a little room above.
pub fn Chart::bounds(self : Chart) -> Bounds {
  if self.y.bounds.span() > 0.0 {
    return self.y.bounds
  }
  let mut low = 0.0
  let mut high = 0.0
  let mut seen = false
  for dataset in self.datasets {
    for point in dataset.points {
      let value = point.1
      if !seen || value < low {
        low = value
      }
      if !seen || value > high {
        high = value
      }
      seen = true
    }
  }
  if !seen {
    return Bounds::new(low=0.0, high=1.0)
  }
  if high <= low {
    high = low + 1.0
  }
  let pad = (high - low) * 0.1
  Bounds::new(low~, high=high + pad)
}

///|
pub impl Widget for Chart with fn render_line(self, row, size) {
  if size.width <= 0 || size.height <= 0 {
    return @strip.Strip::empty()
  }
  let legend_rows = if self.legend && self.datasets.length() > 0 {
    1
  } else {
    0
  }
  let gutter = self.gutter()
  let plot_h = at_least_zero(size.height - legend_rows - self.x_foot())
  let plot_w = at_least_zero(size.width - gutter)
  if row < legend_rows {
    return self.legend_line(size)
  }
  let at = row - legend_rows
  if at >= plot_h {
    return self.foot_line(at - plot_h, plot_w, size, gutter~)
  }
  let plot = self.plot(plot_w, plot_h)
  let segs : Array[@strip.Strip] = [@strip.Strip::blank(gutter, self.style)]
  if gutter > 0 && (at == 0 || at == plot_h - 1 || at == plot_h / 2) {
    segs.clear()
    let mark = self.y_mark(at, plot_h)
    segs.push(
      @strip.Strip::of(
        clip_to(mark, at_least_zero(gutter - 1)) + " ",
        self.label_style,
      ),
    )
  }
  for x in 0..<plot_w {
    match plot[at][x] {
      None => segs.push(@strip.Strip::of(" ", self.style))
      Some((glyph, mark_style)) =>
        segs.push(@strip.Strip::of(glyph, mark_style))
    }
  }
  @strip.Strip::join(segs)
}

///|
pub impl Widget for Chart with fn hint(_self, size) {
  @geom.Size::new(size.width, size.height)
}

///|
pub impl Widget for Chart with fn handle(_self, _ctx, _msg) {
  false
}

///|
pub impl Widget for Chart with fn focusable(_self) {
  false
}

///|
/// The whole plot as glyphs and colours, one cell at a time.
fn Chart::plot(
  self : Chart,
  width : Int32,
  height : Int32,
) -> Array[Array[(String, @style.Style)?]] {
  let rows : Array[Array[(String, @style.Style)?]] = []
  for _ in 0..<height {
    let line : Array[(String, @style.Style)?] = []
    for _ in 0..<width {
      line.push(None)
    }
    rows.push(line)
  }
  if width <= 0 || height <= 0 {
    return rows
  }
  let bounds = self.bounds()
  for dataset in self.datasets {
    let count = dataset.points.length()
    for i in 0..<count {
      let (at_x, at_y) = dataset.points[i]
      let column = self.column_of(at_x, width)
      let row = self.row_of(at_y, bounds, height)
      self.mark(rows, row, column, dataset.kind.marker(), dataset.style)
      if dataset.kind == Scatter || i + 1 >= count {
        continue
      }
      let (next_x, next_y) = dataset.points[i + 1]
      let to_column = self.column_of(next_x, width)
      if to_column == column {
        continue
      }
      let step = if to_column > column { 1 } else { -1 }
      let mut across = column + step
      while across != to_column {
        let part = (across - column).to_double() /
          (to_column - column).to_double()
        let value = at_y + (next_y - at_y) * part
        let line_row = self.row_of(value, bounds, height)
        self.mark(rows, line_row, across, "·", dataset.style)
        across = across + step
      }
    }
  }
  rows
}
