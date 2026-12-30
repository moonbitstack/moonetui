// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub enum Node {
  Leaf(
    id~ : Int32,
    widget~ : &@widget.Widget,
    box~ : @layout.Box,
    name~ : String,
    classes~ : Array[String],
    styles~ : @design.Styles,
  )
  Stack(
    id~ : Int32,
    dir~ : @layout.Dir,
    box~ : @layout.Box,
    gap~ : Int32,
    kids~ : Array[Node],
    name~ : String,
    classes~ : Array[String],
    styles~ : @design.Styles,
  )
  Grid(
    id~ : Int32,
    cols~ : Int32,
    rows~ : Int32,
    gutter~ : Int32,
    box~ : @layout.Box,
    kids~ : Array[Node],
    name~ : String,
    classes~ : Array[String],
    styles~ : @design.Styles,
  )
  Scroll(
    id~ : Int32,
    kid~ : Node,
    box~ : @layout.Box,
    state~ : ScrollState,
    bar~ : @style.Style,
    name~ : String,
    classes~ : Array[String],
    styles~ : @design.Styles,
  )
}

///|
#derive(Eq, Debug)
pub(all) struct Theme {
  sheet : @design.Stylesheet
  focus : Int32
  hover : Int32
  disabled : Array[Int32]
  base : @style.Style
}

///|
pub extend Theme with Debug::{to_repr}

///|
pub extend Theme with Eq::{not_equal, equal}

///|
pub fn Theme::new(
  sheet~ : @design.Stylesheet = @design.Stylesheet::new(),
  focus~ : Int32 = -1,
  hover~ : Int32 = -1,
  disabled~ : Array[Int32] = [],
  base~ : @style.Style = @style.default,
) -> Theme {
  { sheet, focus, hover, disabled, base, }
}

///|
pub fn leaf(
  id : Int32,
  widget : &@widget.Widget,
  box~ : @layout.Box = @layout.Box::new(),
  name~ : String = "",
  classes~ : Array[String] = [],
  styles~ : @design.Styles = @design.empty,
) -> Node {
  Leaf(id~, widget~, box~, name~, classes~, styles~)
}

///|
pub fn column(
  id : Int32,
  kids : Array[Node],
  box~ : @layout.Box = @layout.Box::new(extent=Frac(1)),
  gap~ : Int32 = 0,
  name~ : String = "",
  classes~ : Array[String] = [],
  styles~ : @design.Styles = @design.empty,
) -> Node {
  Stack(id~, dir=Vertical, box~, gap~, kids~, name~, classes~, styles~)
}

///|
pub fn row(
  id : Int32,
  kids : Array[Node],
  box~ : @layout.Box = @layout.Box::new(extent=Frac(1)),
  gap~ : Int32 = 0,
  name~ : String = "",
  classes~ : Array[String] = [],
  styles~ : @design.Styles = @design.empty,
) -> Node {
  Stack(id~, dir=Horizontal, box~, gap~, kids~, name~, classes~, styles~)
}

///|
pub fn grid(
  id : Int32,
  kids : Array[Node],
  cols~ : Int32,
  rows~ : Int32 = 0,
  gutter~ : Int32 = 0,
  box~ : @layout.Box = @layout.Box::new(extent=Frac(1)),
  name~ : String = "",
  classes~ : Array[String] = [],
  styles~ : @design.Styles = @design.empty,
) -> Node {
  Grid(id~, cols~, rows~, gutter~, box~, kids~, name~, classes~, styles~)
}

///|
pub fn scroll(
  id : Int32,
  kid : Node,
  box~ : @layout.Box = @layout.Box::new(extent=Frac(1)),
  state~ : ScrollState = ScrollState::new(),
  bar~ : @style.Style = @style.Style::new(reverse=true),
  name~ : String = "",
  classes~ : Array[String] = [],
  styles~ : @design.Styles = @design.empty,
) -> Node {
  Scroll(id~, kid~, box~, state~, bar~, name~, classes~, styles~)
}

///|
pub fn Node::id(self : Node) -> Int32 {
  match self {
    Leaf(id~, ..) => id
    Stack(id~, ..) => id
    Grid(id~, ..) => id
    Scroll(id~, ..) => id
  }
}

///|
pub fn Node::box(self : Node) -> @layout.Box {
  match self {
    Leaf(box~, ..) => box
    Stack(box~, ..) => box
    Grid(box~, ..) => box
    Scroll(box~, ..) => box
  }
}

///|
pub fn Node::resolve(
  self : Node,
  theme : Theme,
  inherited : @style.Style,
) -> @design.Resolved {
  let (name, id, classes, styles) = match self {
    Leaf(name~, id~, classes~, styles~, ..) => (name, id, classes, styles)
    Stack(name~, id~, classes~, styles~, ..) => (name, id, classes, styles)
    Grid(name~, id~, classes~, styles~, ..) => (name, id, classes, styles)
    Scroll(name~, id~, classes~, styles~, ..) => (name, id, classes, styles)
  }
  let rules = theme.sheet.pick(
    name,
    id,
    classes,
    theme.focus == id,
    hovered=theme.hover == id,
    disabled=theme.disabled.contains(id),
  )
  @design.Resolved::of(rules.merge(styles), inherited)
}

///|
pub fn Node::hint(
  self : Node,
  space : @geom.Size,
  dir : @layout.Dir,
  theme~ : Theme = Theme::new(),
) -> Int32 {
  let res = self.resolve(theme, @style.default)
  let chrome = outer_extent(res, dir)
  match self {
    Leaf(widget~, ..) => @layout.main_of(widget.hint(space), dir) + chrome
    Scroll(kid~, ..) => kid.hint(space, dir, theme~) + chrome
    Grid(cols~, rows~, gutter~, kids~, ..) => {
      let gkids : Array[@layout.GridChild] = []
      for kid in kids {
        let kid_res = kid.resolve(theme, @style.default)
        if !kid_res.hidden {
          gkids.push(
            @layout.GridChild::new(
              col_span=span_of(kid_res.column_span),
              row_span=span_of(kid_res.row_span),
              height=kid.hint(space, Vertical, theme~),
            ),
          )
        }
      }
      if dir == Vertical {
        let slots = @layout.grid_slots(gkids, cols~, rows~)
        let heights = @layout.grid_row_heights(gkids, slots)
        let mut total = gutter * (heights.length() - 1)
        for h in heights {
          total = total + h
        }
        total + chrome
      } else {
        let mut widest = 0
        for kid in kids {
          if !kid.resolve(theme, @style.default).hidden {
            let want = kid.hint(space, Horizontal, theme~)
            if want > widest {
              widest = want
            }
          }
        }
        let cols = if cols < 1 { 1 } else { cols }
        widest * cols + gutter * (cols - 1) + chrome
      }
    }
    Stack(dir=own_dir, gap~, kids~, ..) => {
      let mut total = 0
      let mut widest = 0
      let mut shown = 0
      for kid in kids {
        if kid.resolve(theme, @style.default).hidden {
          continue
        }
        let want = kid.hint(space, dir, theme~)
        total = total + want
        if want > widest {
          widest = want
        }
        shown = shown + 1
      }
      if own_dir == dir {
        total + gap * at_least_zero(shown - 1) + chrome
      } else {
        widest + chrome
      }
    }
  }
}
