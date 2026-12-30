// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn tree_guide(kind : String, gd : Int32) -> String {
  let out = StringBuilder()
  if kind == "space" {
    for _ in 0..<gd {
      out.write_string(" ")
    }
    return out.to_string()
  }
  if kind == "vertical" {
    out.write_string("│")
    let spaces = gd - 1
    for _ in 0..<spaces {
      out.write_string(" ")
    }
    return out.to_string()
  }
  if kind == "terminator" {
    out.write_string("└")
  } else {
    out.write_string("├")
  }
  let dashes = gd - 2
  for _ in 0..<dashes {
    out.write_string("─")
  }
  out.write_string(" ")
  out.to_string()
}

///|
fn prefix_dot(label : String) -> Bool {
  label.length() > 0 && label[0] == 46
}

///|
pub impl Widget for Tree with fn hint(self, _size) {
  let gd = self.depth_cells()
  let leaf_cells = @strip.str_cells(self.icon_leaf)
  let mut widest = 0
  if self.show_root {
    widest = tree_width(self, 0, 0, gd, leaf_cells, widest)
  } else {
    for child in self.nodes[0].children {
      widest = tree_width(self, child, 0, gd, leaf_cells, widest)
    }
  }
  @geom.Size::new(widest, self.line_count())
}

///|
fn tree_width(
  tree : Tree,
  id : Int32,
  depth : Int32,
  gd : Int32,
  leaf_cells : Int32,
  widest : Int32,
) -> Int32 {
  let node = tree.nodes[id]
  let icon = if node.allow_expand { 2 } else { leaf_cells }
  let mut width = depth * gd + icon + @strip.str_cells(node.label)
  if width < widest {
    width = widest
  }
  if node.expanded {
    for child in node.children {
      width = tree_width(tree, child, depth + 1, gd, leaf_cells, width)
    }
  }
  width
}

///|
pub impl Widget for Tree with fn handle(self, ctx, msg) {
  match msg {
    Focus(gained) => {
      self.focused = gained
      ctx.repaint()
      true
    }
    Key(key) => {
      if key.mods.ctrl || key.mods.alt {
        return false
      }
      let shift = key.mods.shift
      match key.code {
        Up => {
          if shift {
            self.cursor_sibling(ctx, -1)
          } else {
            let target = if self.cursor == -1 {
              self.last_line()
            } else {
              self.cursor - 1
            }
            self.move_cursor(target, ctx)
          }
          true
        }
        Down => {
          if shift {
            self.cursor_sibling(ctx, 1)
          } else {
            let target = if self.cursor == -1 { 0 } else { self.cursor + 1 }
            self.move_cursor(target, ctx)
          }
          true
        }
        Left => {
          if shift {
            self.cursor_parent(ctx)
          }
          shift
        }
        Right => {
          if shift {
            self.cursor_parent_next(ctx)
          }
          shift
        }
        PageUp => {
          if shift {
            return false
          }
          let target = if self.cursor == -1 {
            self.last_line()
          } else {
            self.cursor - self.page_step()
          }
          self.move_cursor(target, ctx)
          true
        }
        PageDown => {
          if shift {
            return false
          }
          let target = if self.cursor == -1 {
            0
          } else {
            self.cursor + self.page_step()
          }
          self.move_cursor(target, ctx)
          true
        }
        Home => {
          if shift {
            return false
          }
          self.move_cursor(0, ctx)
          true
        }
        End => {
          if shift {
            return false
          }
          self.move_cursor(self.last_line(), ctx)
          true
        }
        Enter => {
          if shift {
            return false
          }
          self.select_cursor(ctx)
          true
        }
        Char(32) => {
          if shift {
            self.toggle_siblings(ctx)
          } else if key.mods.is_none() {
            self.toggle_cursor(ctx)
          } else {
            return false
          }
          true
        }
        _ => false
      }
    }
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          let y = self.offset + mouse.y
          match self.line_at(y) {
            Some(line) => {
              let gd = self.depth_cells()
              let icon_at = line.depth * gd
              let icon_cells = if self.nodes[line.id].allow_expand {
                @strip.str_cells(self.icon_collapsed)
              } else {
                @strip.str_cells(self.icon_leaf)
              }
              if self.nodes[line.id].allow_expand &&
                mouse.x >= icon_at &&
                mouse.x < icon_at + icon_cells {
                self.toggle_node(line.id, ctx)
              } else {
                self.move_cursor(y, ctx)
                self.select_cursor(ctx)
              }
            }
            None => ()
          }
          true
        }
        Move => {
          let y = self.offset + mouse.y
          let hover = if y >= 0 && y < self.line_count() { y } else { -1 }
          if hover != self.hover {
            self.hover = hover
            ctx.repaint()
          }
          true
        }
        ScrollUp => {
          self.offset = self.offset - 1
          self.follow = false
          self.clamp_offset()
          ctx.repaint()
          true
        }
        ScrollDown => {
          self.offset = self.offset + 1
          self.follow = false
          self.clamp_offset()
          ctx.repaint()
          true
        }
        _ => false
      }
    _ => false
  }
}

///|
pub impl Widget for Tree with fn focusable(_self) {
  true
}

///|
fn Tree::last_line(self : Tree) -> Int32 {
  self.line_count() - 1
}
