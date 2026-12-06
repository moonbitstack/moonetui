// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
pub(all) enum Display {
  Block
  Hidden
}

///|
pub extend Display with Debug::{to_repr}

///|
pub extend Display with Eq::{not_equal, equal}

///|
#derive(Eq, Debug)
pub(all) enum HAlign {
  Left
  Centre
  Right
}

///|
pub extend HAlign with Debug::{to_repr}

///|
pub extend HAlign with Eq::{not_equal, equal}

///|
#derive(Eq, Debug)
pub(all) enum VAlign {
  Top
  Middle
  Bottom
}

///|
pub extend VAlign with Debug::{to_repr}

///|
pub extend VAlign with Eq::{not_equal, equal}

///|
#derive(Eq, Debug)
pub(all) struct Align {
  h : HAlign
  v : VAlign
}

///|
pub extend Align with Debug::{to_repr}

///|
pub extend Align with Eq::{not_equal, equal}

///|
pub fn Align::new(h~ : HAlign = Left, v~ : VAlign = Top) -> Align {
  { h, v, }
}

///|
pub fn Align::main_offset(
  self : Align,
  dir : @layout.Dir,
  slack : Int32,
) -> Int32 {
  let slack = if slack < 0 { 0 } else { slack }
  match dir {
    Vertical =>
      match self.v {
        Top => 0
        Middle => slack / 2
        Bottom => slack
      }
    Horizontal =>
      match self.h {
        Left => 0
        Centre => slack / 2
        Right => slack
      }
  }
}

///|
#derive(Eq, Debug)
pub(all) enum Edge {
  Top
  Right
  Bottom
  Left
}

///|
pub extend Edge with Debug::{to_repr}

///|
pub extend Edge with Eq::{not_equal, equal}

///|
#derive(Eq, Debug)
pub(all) enum EdgeKind {
  Off
  Ascii
  Thin
  Round
  Double
  Heavy
}

///|
pub extend EdgeKind with Debug::{to_repr}

///|
pub extend EdgeKind with Eq::{not_equal, equal}

///|
pub fn EdgeKind::glyphs(self : EdgeKind) -> @widget.Border {
  match self {
    Off => @widget.thin
    Ascii => @widget.ascii
    Thin => @widget.thin
    Round => @widget.round
    Double => @widget.double
    Heavy => @widget.heavy
  }
}

///|
#derive(Eq, Debug)
pub(all) struct Styles {
  display : Display?
  width : @layout.Extent?
  height : @layout.Extent?
  min_width : Int32?
  max_width : Int32?
  min_height : Int32?
  max_height : Int32?
  padding : @geom.Spacing?
  margin : @geom.Spacing?
  border : EdgeKind?
  align : Align?
  dock : Edge?
  anchor : @layout.Anchor?
  pivot : @layout.Pivot?
  column_span : Int32?
  row_span : Int32?
  offset_x : Int32?
  offset_y : Int32?
  transition : Int32?
  scrollbar : @style.Style?
  border_style : @style.Style?
  text : @style.Style?
}

///|
pub extend Styles with Debug::{to_repr}

///|
pub extend Styles with Eq::{not_equal, equal}

///|
pub let empty : Styles = {
  display: None,
  width: None,
  height: None,
  min_width: None,
  max_width: None,
  min_height: None,
  max_height: None,
  padding: None,
  margin: None,
  border: None,
  align: None,
  dock: None,
  anchor: None,
  pivot: None,
  column_span: None,
  row_span: None,
  offset_x: None,
  offset_y: None,
  transition: None,
  scrollbar: None,
  border_style: None,
  text: None,
}

///|
pub fn Styles::new(
  display? : Display,
  width? : @layout.Extent,
  height? : @layout.Extent,
  min_width? : Int32,
  max_width? : Int32,
  min_height? : Int32,
  max_height? : Int32,
  padding? : @geom.Spacing,
  margin? : @geom.Spacing,
  border? : EdgeKind,
  align? : Align,
  dock? : Edge,
  anchor? : @layout.Anchor,
  pivot? : @layout.Pivot,
  column_span? : Int32,
  row_span? : Int32,
  offset_x? : Int32,
  offset_y? : Int32,
  transition? : Int32,
  scrollbar? : @style.Style,
  border_style? : @style.Style,
  text? : @style.Style,
) -> Styles {
  {
    display,
    width,
    height,
    min_width,
    max_width,
    min_height,
    max_height,
    padding,
    margin,
    border,
    align,
    dock,
    anchor,
    pivot,
    column_span,
    row_span,
    offset_x,
    offset_y,
    transition,
    scrollbar,
    border_style,
    text,
  }
}

///|
pub fn Styles::is_empty(self : Styles) -> Bool {
  self == empty
}

///|
pub fn Styles::merge(self : Styles, other : Styles) -> Styles {
  {
    display: pick(other.display, self.display),
    width: pick(other.width, self.width),
    height: pick(other.height, self.height),
    min_width: pick(other.min_width, self.min_width),
    max_width: pick(other.max_width, self.max_width),
    min_height: pick(other.min_height, self.min_height),
    max_height: pick(other.max_height, self.max_height),
    padding: pick(other.padding, self.padding),
    margin: pick(other.margin, self.margin),
    border: pick(other.border, self.border),
    align: pick(other.align, self.align),
    dock: pick(other.dock, self.dock),
    anchor: pick(other.anchor, self.anchor),
    pivot: pick(other.pivot, self.pivot),
    column_span: pick(other.column_span, self.column_span),
    row_span: pick(other.row_span, self.row_span),
    offset_x: pick(other.offset_x, self.offset_x),
    offset_y: pick(other.offset_y, self.offset_y),
    transition: pick(other.transition, self.transition),
    scrollbar: match (self.scrollbar, other.scrollbar) {
      (Some(lower), Some(upper)) => Some(lower.merge(upper))
      (_, Some(upper)) => Some(upper)
      (Some(lower), None) => Some(lower)
      (None, None) => None
    },
    border_style: match (self.border_style, other.border_style) {
      (Some(lower), Some(upper)) => Some(lower.merge(upper))
      (_, Some(upper)) => Some(upper)
      (Some(lower), None) => Some(lower)
      (None, None) => None
    },
    text: match (self.text, other.text) {
      (Some(lower), Some(upper)) => Some(lower.merge(upper))
      (_, Some(upper)) => Some(upper)
      (Some(lower), None) => Some(lower)
      (None, None) => None
    },
  }
}

///|
fn[T] pick(over : T?, under : T?) -> T? {
  match over {
    Some(value) => Some(value)
    None => under
  }
}

///|
#derive(Eq, Debug)
pub(all) struct Resolved {
  hidden : Bool
  margin : @geom.Spacing
  padding : @geom.Spacing
  border : EdgeKind
  align : Align
  dock : Edge?
  anchor : @layout.Anchor?
  pivot : @layout.Pivot
  column_span : Int32?
  row_span : Int32?
  offset_x : Int32
  offset_y : Int32
  transition : Int32
  scrollbar : @style.Style?
  border_style : @style.Style?
  width : @layout.Extent?
  height : @layout.Extent?
  min_width : Int32?
  max_width : Int32?
  min_height : Int32?
  max_height : Int32?
  text : @style.Style
}

///|
pub extend Resolved with Debug::{to_repr}

///|
pub extend Resolved with Eq::{not_equal, equal}

///|
pub let bare : Resolved = {
  hidden: false,
  margin: { top: 0, right: 0, bottom: 0, left: 0, },
  padding: { top: 0, right: 0, bottom: 0, left: 0, },
  border: Off,
  align: Align::new(),
  dock: None,
  anchor: None,
  pivot: TopLeft,
  column_span: None,
  row_span: None,
  offset_x: 0,
  offset_y: 0,
  transition: 0,
  scrollbar: None,
  border_style: None,
  width: None,
  height: None,
  min_width: None,
  max_width: None,
  min_height: None,
  max_height: None,
  text: @style.default,
}

///|
pub fn Resolved::of(styles : Styles, inherited : @style.Style) -> Resolved {
  let text = match styles.text {
    Some(own) => inherited.merge(own)
    None => inherited
  }
  {
    hidden: match styles.display {
      Some(Hidden) => true
      _ => false
    },
    margin: styles.margin.unwrap_or(bare.margin),
    padding: styles.padding.unwrap_or(bare.padding),
    border: styles.border.unwrap_or(bare.border),
    align: styles.align.unwrap_or(bare.align),
    dock: styles.dock,
    anchor: styles.anchor,
    pivot: styles.pivot.unwrap_or(bare.pivot),
    column_span: styles.column_span,
    row_span: styles.row_span,
    offset_x: styles.offset_x.unwrap_or(0),
    offset_y: styles.offset_y.unwrap_or(0),
    transition: match styles.transition {
      Some(ms) => if ms < 0 { 0 } else { ms }
      None => 0
    },
    scrollbar: styles.scrollbar,
    border_style: styles.border_style,
    width: styles.width,
    height: styles.height,
    min_width: styles.min_width,
    max_width: styles.max_width,
    min_height: styles.min_height,
    max_height: styles.max_height,
    text,
  }
}

///|
pub fn Resolved::box(
  self : Resolved,
  dir : @layout.Dir,
  base : @layout.Box,
) -> @layout.Box {
  let main = match dir {
    Vertical => self.height.unwrap_or(base.extent)
    Horizontal => self.width.unwrap_or(base.extent)
  }
  let min = match dir {
    Vertical => self.min_height.unwrap_or(base.min)
    Horizontal => self.min_width.unwrap_or(base.min)
  }
  let max = match dir {
    Vertical => self.max_height.unwrap_or(base.max)
    Horizontal => self.max_width.unwrap_or(base.max)
  }
  { ..base, extent: main, min, max, }
}

///|
pub fn Resolved::content_region(
  self : Resolved,
  area : @geom.Region,
) -> @geom.Region {
  let ring = match self.border {
    Off => @geom.Spacing::all(0)
    _ => @geom.Spacing::all(1)
  }
  ring.add(self.padding).shrink_region(area)
}

///|
pub fn Resolved::has_chrome(self : Resolved) -> Bool {
  self.border != Off || !self.padding.is_zero() || !self.text.is_default()
}

///|
#derive(Eq, Debug)
pub(all) struct Decor {
  border : EdgeKind
  style : @style.Style
  size : @geom.Size
}

///|
pub extend Decor with Debug::{to_repr}

///|
pub extend Decor with Eq::{not_equal, equal}

///|
pub fn Decor::line(
  self : Decor,
  row : Int32,
  edge? : @style.Style,
) -> @strip.Strip {
  self.frame_line(@geom.Spacing::all(0), row, None, edge?)
}

///|
pub fn Decor::frame_line(
  self : Decor,
  padding : @geom.Spacing,
  row : Int32,
  content : @strip.Strip?,
  edge? : @style.Style,
) -> @strip.Strip {
  let width = self.size.width
  let height = self.size.height
  if width <= 0 || height <= 0 {
    return @strip.Strip::empty()
  }
  let ring = match self.border {
    Off => 0
    _ => 1
  }
  let inner_w = at_least_zero(width - 2 * ring - padding.width())
  let body = match content {
    Some(strip) =>
      @strip.Strip::join([
        @strip.Strip::blank(padding.left, self.style),
        strip.pad_to(inner_w, self.style),
        @strip.Strip::blank(
          width - 2 * ring - inner_w - padding.left,
          self.style,
        ),
      ])
    None => @strip.Strip::blank(width - 2 * ring, self.style)
  }
  match self.border {
    Off =>
      match content {
        Some(_) => body
        None => @strip.Strip::blank(width, self.style)
      }
    kind => {
      let border = edge.unwrap_or(self.style)
      if row == 0 || row == height - 1 {
        @widget.frame(
          kind.glyphs(),
          row,
          self.size,
          border,
          @strip.Strip::empty(),
        )
      } else {
        @widget.frame(kind.glyphs(), row, self.size, border, body)
      }
    }
  }
}

///|
fn at_least_zero(value : Int32) -> Int32 {
  if value < 0 {
    0
  } else {
    value
  }
}
