// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub fn Tree::show_root(self : Tree, show : Bool) -> Unit {
  self.show_root = show
  self.cursor = -1
}

///|
pub fn Tree::show_guides(self : Tree, show : Bool) -> Unit {
  self.show_guides = show
}

///|
pub fn Tree::set_guide_depth(self : Tree, depth : Int32) -> Unit {
  self.guide_depth = clamp(depth, 2, 10)
}

///|
pub fn Tree::set_auto_expand(self : Tree, auto : Bool) -> Unit {
  self.auto_expand = auto
}

///|
pub fn Tree::clear(self : Tree) -> Unit {
  let root = self.nodes[0]
  root.children.clear()
  root.loaded = false
  self.nodes.truncate(1)
  self.cursor = -1
  self.offset = 0
}

///|
pub fn Tree::reset(self : Tree, label : String, data~ : String = "") -> Unit {
  self.clear()
  self.nodes[0].label = label
  self.nodes[0].data = data
}

///|
pub fn Tree::line_count(self : Tree) -> Int32 {
  if self.show_root {
    tree_count(self, 0)
  } else {
    let mut total = 0
    for child in self.nodes[0].children {
      total = total + tree_count(self, child)
    }
    total
  }
}

///|
fn tree_count(tree : Tree, id : Int32) -> Int32 {
  let node = tree.nodes[id]
  let mut total = 1
  if node.expanded {
    for child in node.children {
      total = total + tree_count(tree, child)
    }
  }
  total
}

///|
fn Tree::depth_cells(self : Tree) -> Int32 {
  clamp(self.guide_depth, 2, 10)
}

///|
fn Tree::line_at(self : Tree, y : Int32) -> TreeLine? {
  if y < 0 {
    return None
  }
  let flags : Array[Bool] = []
  if self.show_root {
    let (_, found) = tree_find(self, 0, -1, 0, -1, 0, 0, true, flags, y)
    return found
  }
  let count = self.nodes[0].children.length()
  let mut skip = y
  for i in 0..<count {
    let child = self.nodes[0].children[i]
    let (used, found) = tree_find(
      self,
      child,
      0,
      i,
      -1,
      0,
      0,
      i == count - 1,
      flags,
      skip,
    )
    skip = skip - used
    if found is Some(_) {
      return found
    }
    if skip < 0 {
      return None
    }
  }
  None
}

///|
fn tree_find(
  tree : Tree,
  id : Int32,
  parent : Int32,
  at : Int32,
  grandparent : Int32,
  parent_at : Int32,
  depth : Int32,
  last : Bool,
  flags : Array[Bool],
  skip : Int32,
) -> (Int32, TreeLine?) {
  if skip == 0 {
    let own : Array[Bool] = []
    for flag in flags {
      own.push(flag)
    }
    return (
      1,
      Some({ id, parent, at, grandparent, parent_at, depth, last, flags: own, }),
    )
  }
  let node = tree.nodes[id]
  let mut used = 1
  if node.expanded {
    let count = node.children.length()
    for i in 0..<count {
      if used > skip {
        break
      }
      // Guides cover the ancestors strictly between the path top and
      // the node, so the top's own flag is never pushed.
      if depth > 0 {
        flags.push(last)
      }
      let (sub, found) = tree_find(
        tree,
        node.children[i],
        id,
        i,
        parent,
        at,
        depth + 1,
        i == count - 1,
        flags,
        skip - used,
      )
      if depth > 0 {
        ignore(flags.pop())
      }
      used = used + sub
      if found is Some(_) {
        return (used, found)
      }
    }
  }
  (used, None)
}

///|
fn Tree::line_of(self : Tree, id : Int32) -> Int32 {
  if self.show_root {
    return tree_index(self, 0, 0, id)
  }
  let mut index = 0
  for child in self.nodes[0].children {
    let at = tree_index(self, child, index, id)
    if at >= 0 {
      return at
    }
    index = index + tree_count(self, child)
  }
  -1
}

///|
fn tree_index(tree : Tree, id : Int32, index : Int32, want : Int32) -> Int32 {
  if id == want {
    return index
  }
  let node = tree.nodes[id]
  if node.expanded {
    let mut at = index + 1
    for child in node.children {
      let found = tree_index(tree, child, at, want)
      if found >= 0 {
        return found
      }
      at = at + tree_count(tree, child)
    }
  }
  -1
}

///|
pub impl Widget for Tree with fn render_line(self, row, size) {
  self.scroll_to_fit(size.height)
  let y = self.offset + row
  let line = self.line_at(y)
  match line {
    None => @strip.Strip::blank(size.width, self.style)
    Some(line) => {
      let gd = self.depth_cells()
      let segs : Array[@strip.Seg] = []
      for flag in line.flags {
        let kind = if flag || !self.show_guides { "space" } else { "vertical" }
        segs.push(@strip.Seg::new(tree_guide(kind, gd), self.guide_style))
      }
      if line.depth > 0 {
        let kind = if !self.show_guides {
          "space"
        } else if line.last {
          "terminator"
        } else {
          "cross"
        }
        segs.push(@strip.Seg::new(tree_guide(kind, gd), self.guide_style))
      }
      let node = self.nodes[line.id]
      let style = if self.cursor == y && self.focused {
        self.cursor_style
      } else if self.hover == y {
        self.hover_style
      } else if self.dim_hidden && prefix_dot(node.label) {
        @style.Style::new(dim=true)
      } else {
        self.style
      }
      let icon = if node.allow_expand {
        if node.expanded {
          self.icon_open
        } else {
          self.icon_collapsed
        }
      } else {
        self.icon_leaf
      }
      let used = line.depth * gd + @strip.str_cells(icon)
      let mut remaining = size.width - used
      if remaining < 0 {
        remaining = 0
      }
      if @strip.str_cells(icon) > 0 {
        segs.push(@strip.Seg::new(icon, style))
      }
      segs.push(@strip.Seg::new(clip_to(node.label, remaining), style))
      @strip.Strip::from_segs(segs).pad_to(size.width, self.style)
    }
  }
}
