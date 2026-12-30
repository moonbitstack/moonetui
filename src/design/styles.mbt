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
