// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn Tree::page_step(self : Tree) -> Int32 {
  if self.seen > 1 {
    self.seen - 1
  } else {
    1
  }
}

///|
fn Tree::move_cursor(self : Tree, line : Int32, ctx : Ctx) -> Unit {
  let total = self.line_count()
  if total == 0 {
    return
  }
  let at = clamp(line, 0, total - 1)
  if at == self.cursor {
    return
  }
  self.cursor = at
  self.follow = true
  match self.line_at(at) {
    Some(found) => ctx.emit(Highlighted(id=ctx.id, index=found.id))
    None => ()
  }
  ctx.repaint()
}

///|
fn Tree::node_at(self : Tree, line : Int32) -> Int32 {
  match self.line_at(line) {
    Some(found) => found.id
    None => -1
  }
}

///|
fn Tree::select_cursor(self : Tree, ctx : Ctx) -> Unit {
  if self.cursor < 0 {
    return
  }
  let id = self.node_at(self.cursor)
  if id < 0 {
    return
  }
  ctx.emit(Selected(id=ctx.id, index=id))
  if self.auto_expand {
    self.toggle_node(id, ctx)
  }
}

///|
fn Tree::toggle_cursor(self : Tree, ctx : Ctx) -> Unit {
  if self.cursor < 0 {
    return
  }
  let id = self.node_at(self.cursor)
  if id >= 0 {
    self.toggle_node(id, ctx)
  }
}

///|
fn Tree::toggle_node(self : Tree, id : Int32, ctx : Ctx) -> Unit {
  if !self.nodes[id].allow_expand {
    return
  }
  let on = !self.nodes[id].expanded
  self.nodes[id].expanded = on
  ctx.emit(ToggledAt(id=ctx.id, index=id, on~))
  ctx.repaint()
}

///|
fn Tree::toggle_siblings(self : Tree, ctx : Ctx) -> Unit {
  if self.cursor < 0 {
    return
  }
  let line = self.line_at(self.cursor)
  let parent = match line {
    Some(found) => found.parent
    None => -1
  }
  if parent < 0 {
    return
  }
  let siblings = self.nodes[parent].children
  let mut all_collapsed = true
  for child in siblings {
    if self.nodes[child].allow_expand && self.nodes[child].expanded {
      all_collapsed = false
    }
  }
  for child in siblings {
    if !self.nodes[child].allow_expand {
      continue
    }
    let target = all_collapsed
    if self.nodes[child].expanded != target {
      self.nodes[child].expanded = target
      ctx.emit(ToggledAt(id=ctx.id, index=child, on=target))
    }
  }
  ctx.repaint()
}

///|
fn Tree::cursor_parent(self : Tree, ctx : Ctx) -> Unit {
  if self.cursor < 0 {
    return
  }
  let parent = match self.line_at(self.cursor) {
    Some(found) => found.parent
    None => -1
  }
  if parent < 0 {
    return
  }
  self.move_cursor(self.line_of(parent), ctx)
}

///|
/// Move to the next sibling of the cursor node's parent; a missing target
/// falls to the top.
fn Tree::cursor_parent_next(self : Tree, ctx : Ctx) -> Unit {
  if self.cursor < 0 {
    return
  }
  let line = match self.line_at(self.cursor) {
    Some(found) => found
    None => return
  }
  if line.parent < 0 {
    return
  }
  match self.after_sibling(line) {
    Some(target) => self.move_cursor(target, ctx)
    None => self.cursor_reset(ctx)
  }
}

///|
/// The next sibling of the cursor node's parent; a missing target resets
/// the cursor.
fn Tree::after_sibling(self : Tree, line : TreeLine) -> Int32? {
  if line.grandparent < 0 {
    return None
  }
  let parent_siblings = self.nodes[line.grandparent].children
  if line.parent_at + 1 < parent_siblings.length() {
    return Some(self.line_of(parent_siblings[line.parent_at + 1]))
  }
  None
}

///|
fn Tree::cursor_reset(self : Tree, ctx : Ctx) -> Unit {
  if self.cursor == -1 {
    return
  }
  self.cursor = -1
  ctx.repaint()
}

///|
fn Tree::cursor_sibling(self : Tree, ctx : Ctx, direction : Int32) -> Unit {
  if self.cursor < 0 {
    return
  }
  let line = match self.line_at(self.cursor) {
    Some(found) => found
    None => return
  }
  if line.parent < 0 {
    return
  }
  let siblings = self.nodes[line.parent].children
  let at = line.at + direction
  if at >= 0 && at < siblings.length() {
    self.move_cursor(self.line_of(siblings[at]), ctx)
    return
  }
  if direction < 0 {
    self.cursor_parent(ctx)
    return
  }
  match self.after_sibling(line) {
    Some(target) => self.move_cursor(target, ctx)
    None => self.cursor_reset(ctx)
  }
}

///|
fn Tree::scroll_to_fit(self : Tree, height : Int32) -> Unit {
  self.seen = height
  let total = self.line_count()
  if self.cursor >= total {
    self.cursor = -1
  }
  if self.follow && self.cursor >= 0 {
    if self.cursor < self.offset {
      self.offset = self.cursor
    } else if height > 0 && self.cursor >= self.offset + height {
      self.offset = self.cursor - height + 1
    }
  }
  self.follow = false
  self.clamp_offset()
}

///|
fn Tree::clamp_offset(self : Tree) -> Unit {
  let total = self.line_count()
  let max = total - self.seen
  self.offset = clamp(self.offset, 0, if max < 0 { 0 } else { max })
}

///|
pub extend Tree with Debug::{to_repr}

///|
pub extend Tree with Eq::{not_equal, equal}

///|
pub extend Tree with Widget::{focusable, handle, hint, render_line}

///|
pub extend TreeNode with Debug::{to_repr}

///|
pub extend TreeNode with Eq::{not_equal, equal}
