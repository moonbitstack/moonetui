// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn apply_prop(
  st : Styles,
  name : String,
  value : String,
  vars : Map[String, String],
  line : Int32,
) -> Styles raise TcssError {
  let v = if value.has_prefix("$") {
    vars.get(value[1:].to_owned()).unwrap_or(value)
  } else {
    value
  }
  match name {
    "display" =>
      match v {
        "block" => st.merge(Styles::new(display=Display::Block))
        "hidden" | "none" => st.merge(Styles::new(display=Display::Hidden))
        _ => raise BadValue(line~, col=1, name~, value=v)
      }
    "width" =>
      match parse_extent(v) {
        Some(ext) => st.merge(Styles::new(width=ext))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "height" =>
      match parse_extent(v) {
        Some(ext) => st.merge(Styles::new(height=ext))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "min-width" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(min_width=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "max-width" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(max_width=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "min-height" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(min_height=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "max-height" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(max_height=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "padding" =>
      match parse_spacing(v) {
        Some(sp) => st.merge(Styles::new(padding=sp))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "margin" =>
      match parse_spacing(v) {
        Some(sp) => st.merge(Styles::new(margin=sp))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "border" =>
      match v {
        "off" | "none" => st.merge(Styles::new(border=EdgeKind::Off))
        "ascii" => st.merge(Styles::new(border=EdgeKind::Ascii))
        "thin" => st.merge(Styles::new(border=EdgeKind::Thin))
        "round" => st.merge(Styles::new(border=EdgeKind::Round))
        "double" => st.merge(Styles::new(border=EdgeKind::Double))
        "heavy" => st.merge(Styles::new(border=EdgeKind::Heavy))
        _ => raise BadValue(line~, col=1, name~, value=v)
      }
    "dock" =>
      match v {
        "top" => st.merge(Styles::new(dock=Edge::Top))
        "right" => st.merge(Styles::new(dock=Edge::Right))
        "bottom" => st.merge(Styles::new(dock=Edge::Bottom))
        "left" => st.merge(Styles::new(dock=Edge::Left))
        _ => raise BadValue(line~, col=1, name~, value=v)
      }
    "column-span" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(column_span=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "row-span" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(row_span=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "offset-x" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(offset_x=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "offset-y" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(offset_y=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "transition" =>
      match parse_int32_strict(v) {
        Some(n) => st.merge(Styles::new(transition=n))
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "color" =>
      match parse_colour(v, vars) {
        Some(c) => {
          let base = st.text.unwrap_or(@style.default)
          st.merge(Styles::new(text={ ..base, fg: c, }))
        }
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    "background" =>
      match parse_colour(v, vars) {
        Some(c) => {
          let base = st.text.unwrap_or(@style.default)
          st.merge(Styles::new(text={ ..base, bg: c, }))
        }
        None => raise BadValue(line~, col=1, name~, value=v)
      }
    _ => raise UnknownProperty(line~, col=1, name~)
  }
}

///|
/// Parse a declarative `.tcss` stylesheet text into a typed `Stylesheet`.
pub fn Stylesheet::parse(
  text : String,
  vars~ : Map[String, String] = {},
) -> Stylesheet raise TcssError {
  let clean = tcss_strip_comments(text)
  let sheet = Stylesheet::new()
  let mut line = 1
  let mut i = 0
  let n = clean.length()
  while i < n {
    let ch = clean[i]
    if ch == ' ' || ch == '\t' || ch == '\r' {
      i = i + 1
      continue
    }
    if ch == '\n' {
      line = line + 1
      i = i + 1
      continue
    }
    if ch == '$' {
      let mut j = i
      while j < n && clean[j] != ';' && clean[j] != '\n' {
        j = j + 1
      }
      let stmt = clean[i:j].to_owned()
      match stmt.find(":") {
        Some(pos) => {
          let key = tcss_trim(stmt[1:pos].to_owned())
          let val = tcss_trim(stmt[pos + 1:].to_owned())
          vars.set(key, val)
        }
        None => raise BadSyntax(line~, col=1, msg="expected ':' in variable")
      }
      i = if j < n && clean[j] == ';' { j + 1 } else { j }
      continue
    }
    let sel_start = i
    let sel_line = line
    while i < n && clean[i] != '{' {
      if clean[i] == '\n' {
        line = line + 1
      }
      i = i + 1
    }
    if i >= n {
      raise BadSyntax(line=sel_line, col=1, msg="expected '{'")
    }
    let sel_text = clean[sel_start:i].to_owned()
    let sel = parse_selector(sel_text, sel_line)
    i = i + 1
    let body_start = i
    while i < n && clean[i] != '}' {
      if clean[i] == '\n' {
        line = line + 1
      }
      i = i + 1
    }
    if i >= n {
      raise BadSyntax(line=sel_line, col=1, msg="expected '}'")
    }
    let body_text = clean[body_start:i].to_owned()
    let mut st = empty
    for decl in body_text.split(";") {
      let item = tcss_trim(decl.to_owned())
      if item.is_empty() {
        continue
      }
      match item.find(":") {
        Some(pos) => {
          let key = tcss_trim(item[:pos].to_owned())
          let val = tcss_trim(item[pos + 1:].to_owned())
          st = apply_prop(st, key, val, vars, sel_line)
        }
        None =>
          raise BadSyntax(
            line=sel_line,
            col=1,
            msg="expected ':' in declaration",
          )
      }
    }
    sheet.add(sel, st)
    i = i + 1
  }
  sheet
}
