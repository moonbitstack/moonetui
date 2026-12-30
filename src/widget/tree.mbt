// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
#derive(Eq, Debug)
pub struct TreeNode {
  mut label : String
  mut data : String
  mut expanded : Bool
  mut allow_expand : Bool
  mut loaded : Bool
  children : Array[Int32]
  parent : Int32
}

///|
pub fn TreeNode::new(
  label~ : String,
  data~ : String = "",
  expand~ : Bool = false,
  allow_expand~ : Bool = true,
  parent~ : Int32 = -1,
) -> TreeNode {
  {
    label,
    data,
    expanded: expand,
    allow_expand,
    loaded: false,
    children: [],
    parent,
  }
}

///|
pub fn TreeNode::label(self : TreeNode) -> String {
  self.label
}

///|
pub fn TreeNode::is_expanded(self : TreeNode) -> Bool {
  self.expanded
}

///|
priv struct TreeLine {
  id : Int32
  parent : Int32
  at : Int32
  grandparent : Int32
  parent_at : Int32
  depth : Int32
  last : Bool
  flags : Array[Bool]
}

///|
#derive(Eq, Debug)
pub struct Tree {
  nodes : Array[TreeNode]
  mut show_root : Bool
  mut show_guides : Bool
  mut guide_depth : Int32
  mut auto_expand : Bool
  mut cursor : Int32
  mut hover : Int32
  mut offset : Int32
  mut seen : Int32
  mut follow : Bool
  mut focused : Bool
  icon_collapsed : String
  icon_open : String
  icon_leaf : String
  dim_hidden : Bool
  style : @style.Style
  guide_style : @style.Style
  cursor_style : @style.Style
  hover_style : @style.Style
}

///|
pub fn Tree::new(
  root_label~ : String,
  root_data~ : String = "",
  show_root~ : Bool = true,
  icon_collapsed~ : String = "▶ ",
  icon_open~ : String = "▼ ",
  icon_leaf~ : String = "",
  dim_hidden~ : Bool = false,
  style~ : @style.Style = @style.Style::new(),
  guide_style~ : @style.Style = @style.Style::new(dim=true),
  cursor_style~ : @style.Style = @style.Style::new(reverse=true),
  hover_style~ : @style.Style = @style.Style::new(bold=true),
) -> Tree {
  {
    nodes: [TreeNode::new(label=root_label, data=root_data)],
    show_root,
    show_guides: true,
    guide_depth: 4,
    auto_expand: true,
    cursor: -1,
    hover: -1,
    offset: 0,
    seen: 0,
    follow: true,
    focused: false,
    icon_collapsed,
    icon_open,
    icon_leaf,
    dim_hidden,
    style,
    guide_style,
    cursor_style,
    hover_style,
  }
}

///|
pub fn Tree::root_id(_self : Tree) -> Int32 {
  0
}

///|
pub fn Tree::add(
  self : Tree,
  parent : Int32,
  label : String,
  data~ : String = "",
  expand~ : Bool = false,
  allow_expand~ : Bool = true,
) -> Int32 {
  let id = self.nodes.length()
  self.nodes.push(TreeNode::new(label~, data~, expand~, allow_expand~, parent~))
  self.nodes[parent].children.push(id)
  id
}

///|
pub fn Tree::add_leaf(
  self : Tree,
  parent : Int32,
  label : String,
  data~ : String = "",
) -> Int32 {
  self.add(parent, label, data~, expand=false, allow_expand=false)
}

///|
pub fn Tree::node(self : Tree, id : Int32) -> TreeNode {
  self.nodes[id]
}

///|
pub fn Tree::label(self : Tree, id : Int32) -> String {
  self.nodes[id].label
}

///|
pub fn Tree::set_label(self : Tree, id : Int32, label : String) -> Unit {
  self.nodes[id].label = label
}

///|
pub fn Tree::data(self : Tree, id : Int32) -> String {
  self.nodes[id].data
}

///|
pub fn Tree::set_data(self : Tree, id : Int32, data : String) -> Unit {
  self.nodes[id].data = data
}

///|
pub fn Tree::children(self : Tree, id : Int32) -> Array[Int32] {
  let out : Array[Int32] = []
  for child in self.nodes[id].children {
    out.push(child)
  }
  out
}

///|
pub fn Tree::is_expanded(self : Tree, id : Int32) -> Bool {
  self.nodes[id].expanded
}

///|
pub fn Tree::expand(self : Tree, id : Int32) -> Unit {
  self.nodes[id].expanded = true
}

///|
pub fn Tree::collapse(self : Tree, id : Int32) -> Unit {
  self.nodes[id].expanded = false
}

///|
pub fn Tree::expand_all(self : Tree, id : Int32) -> Unit {
  self.nodes[id].expanded = true
  for child in self.nodes[id].children {
    self.expand_all(child)
  }
}

///|
pub fn Tree::collapse_all(self : Tree, id : Int32) -> Unit {
  self.nodes[id].expanded = false
  for child in self.nodes[id].children {
    self.collapse_all(child)
  }
}

///|
pub fn Tree::allow_expand(self : Tree, id : Int32) -> Bool {
  self.nodes[id].allow_expand
}

///|
pub fn Tree::set_allow_expand(self : Tree, id : Int32, allow : Bool) -> Unit {
  self.nodes[id].allow_expand = allow
}

///|
pub fn Tree::remove_children(self : Tree, id : Int32) -> Unit {
  for child in self.nodes[id].children {
    self.remove_children(child)
    self.nodes[child].children.clear()
  }
  self.nodes[id].children.clear()
  self.nodes[id].loaded = false
}

///|
pub fn Tree::cursor_line(self : Tree) -> Int32 {
  self.cursor
}

///|
pub fn Tree::cursor_node(self : Tree) -> Int32 {
  match self.line_at(self.cursor) {
    Some(line) => line.id
    None => -1
  }
}
