// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub fn Node::find(self : Node, id : Int32) -> &@widget.Widget? {
  match self {
    Leaf(id=own, widget~, ..) => if own == id { Some(widget) } else { None }
    Stack(kids~, ..) => {
      for kid in kids {
        match kid.find(id) {
          Some(found) => return Some(found)
          None => ()
        }
      }
      None
    }
    Grid(kids~, ..) => {
      for kid in kids {
        match kid.find(id) {
          Some(found) => return Some(found)
          None => ()
        }
      }
      None
    }
    Scroll(kid~, ..) => kid.find(id)
  }
}

///|
/// Visit every widget in the tree with its node id.
fn Node::each_leaf(self : Node, f : (Int32, &@widget.Widget) -> Unit) -> Unit {
  match self {
    Leaf(id~, widget~, ..) => f(id, widget)
    Stack(kids~, ..) | Grid(kids~, ..) =>
      for kid in kids {
        kid.each_leaf(f)
      }
    Scroll(kid~, ..) => kid.each_leaf(f)
  }
}

///|
pub fn Node::focus_ring(
  self : Node,
  theme~ : Theme = Theme::new(),
) -> Array[Int32] {
  let out : Array[Int32] = []
  self.collect_focusable(out, theme)
  out
}

///|
/// A node hidden by its styles takes its whole subtree out of the ring.
fn Node::collect_focusable(
  self : Node,
  out : Array[Int32],
  theme : Theme,
) -> Unit {
  if self.resolve(theme, @style.default).hidden {
    return
  }
  match self {
    Leaf(id~, widget~, ..) => if widget.focusable() { out.push(id) }
    Stack(kids~, ..) | Grid(kids~, ..) =>
      for kid in kids {
        kid.collect_focusable(out, theme)
      }
    Scroll(id~, kid~, ..) => {
      out.push(id)
      kid.collect_focusable(out, theme)
    }
  }
}

///|
pub fn Node::contains_id(self : Node, id : Int32) -> Bool {
  if self.id() == id {
    return true
  }
  match self {
    Leaf(..) => false
    Stack(kids~, ..) => {
      for kid in kids {
        if kid.contains_id(id) {
          return true
        }
      }
      false
    }
    Grid(kids~, ..) => {
      for kid in kids {
        if kid.contains_id(id) {
          return true
        }
      }
      false
    }
    Scroll(kid~, ..) => kid.contains_id(id)
  }
}

///|
/// The innermost scroll container holding this id, deepest first. A scroll
/// counts itself, so the container holding key focus scrolls on the keys the
/// widget under focus did not take.
pub fn Node::scroll_around(self : Node, id : Int32) -> (Int32, ScrollState)? {
  match self {
    Leaf(..) => None
    Stack(kids~, ..) => {
      for kid in kids {
        match kid.scroll_around(id) {
          Some(found) => return Some(found)
          None => ()
        }
      }
      None
    }
    Grid(kids~, ..) => {
      for kid in kids {
        match kid.scroll_around(id) {
          Some(found) => return Some(found)
          None => ()
        }
      }
      None
    }
    Scroll(id=own, kid~, state~, ..) =>
      match kid.scroll_around(id) {
        Some(found) => Some(found)
        None =>
          if own == id || kid.contains_id(id) {
            Some((own, state))
          } else {
            None
          }
      }
  }
}

///|
/// How far an anchored box reaches along `dir`: the width or height its own
/// styles name, and otherwise what its content asks for. An anchored box is
/// laid out against the parent, so a size it states outright is the one to
/// use rather than the flow's.
fn anchored_extent(
  kid : Node,
  res : @design.Resolved,
  dir : @layout.Dir,
  space : @geom.Size,
  theme : Theme,
) -> Int32 {
  let own = match dir {
    Vertical => res.height
    Horizontal => res.width
  }
  match own {
    Some(Cells(n)) => if n < 0 { 0 } else { n }
    Some(Pct(p)) => @layout.main_of(space, dir) * p / 100
    _ => kid.hint(space, dir, theme~)
  }
}

///|
fn span_of(span : Int32?) -> Int32 {
  match span {
    Some(value) => if value < 1 { 1 } else { value }
    None => 1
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
