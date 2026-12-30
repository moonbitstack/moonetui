// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Declarative `.tcss` parse error with 1-based line and column location.
#derive(Eq, Debug)
pub(all) suberror TcssError {
  BadSyntax(line~ : Int32, col~ : Int32, msg~ : String)
  UnknownProperty(line~ : Int32, col~ : Int32, name~ : String)
  BadValue(line~ : Int32, col~ : Int32, name~ : String, value~ : String)
}

///|
pub extend TcssError with Eq::{equal, not_equal}

///|
pub extend TcssError with Debug::{to_repr}

///|
fn tcss_trim(s : String) -> String {
  s.trim().to_owned()
}

///|
fn tcss_strip_comments(src : String) -> String {
  let buf = StringBuilder()
  let mut i = 0
  let n = src.length()
  while i < n {
    if i + 1 < n && src[i] == '/' && src[i + 1] == '*' {
      i = i + 2
      while i + 1 < n && !(src[i] == '*' && src[i + 1] == '/') {
        if src[i] == '\n' {
          buf.write_char('\n')
        }
        i = i + 1
      }
      if i + 1 < n {
        i = i + 2
      }
      continue
    }
    buf.write_char(src[i].to_int().unsafe_to_char())
    i = i + 1
  }
  buf.to_string()
}

///|
fn parse_int32_strict(s : String) -> Int32? {
  let t = tcss_trim(s)
  if t.is_empty() {
    return None
  }
  let mut i = 0
  let mut neg = false
  if t[0] == '-' {
    neg = true
    i = 1
  } else if t[0] == '+' {
    i = 1
  }
  if i >= t.length() {
    return None
  }
  let mut acc = 0
  while i < t.length() {
    let ch = t[i].to_int()
    if ch < 48 || ch > 57 {
      return None
    }
    acc = acc * 10 + (ch - 48)
    i = i + 1
  }
  Some(if neg { -acc } else { acc })
}

///|
fn parse_extent(raw : String) -> @layout.Extent? {
  let t = tcss_trim(raw)
  if t == "auto" {
    return Some(@layout.Extent::Auto)
  }
  if t.has_suffix("fr") {
    let num = t[:t.length() - 2].to_owned()
    return parse_int32_strict(num).map(n => @layout.Extent::Frac(n))
  }
  if t.has_suffix("%") {
    let num = t[:t.length() - 1].to_owned()
    return parse_int32_strict(num).map(n => @layout.Extent::Pct(n))
  }
  if t.has_suffix("px") || t.has_suffix("ch") {
    let num = t[:t.length() - 2].to_owned()
    return parse_int32_strict(num).map(n => @layout.Extent::Cells(n))
  }
  parse_int32_strict(t).map(n => @layout.Extent::Cells(n))
}

///|
fn parse_spacing(raw : String) -> @geom.Spacing? {
  let parts : Array[Int32] = []
  for part in raw.split(" ") {
    let t = tcss_trim(part.to_owned())
    if t.is_empty() {
      continue
    }
    match parse_int32_strict(t) {
      Some(v) => parts.push(v)
      None => return None
    }
  }
  match parts.length() {
    1 => Some(@geom.Spacing::all(parts[0]))
    2 =>
      Some({ top: parts[0], right: parts[1], bottom: parts[0], left: parts[1], })
    4 =>
      Some({ top: parts[0], right: parts[1], bottom: parts[2], left: parts[3], })
    _ => None
  }
}

///|
fn parse_selector(raw : String, line : Int32) -> Sel raise TcssError {
  let s = tcss_trim(raw)
  if s.is_empty() {
    raise BadSyntax(line~, col=1, msg="empty selector")
  }
  let mut name = ""
  let mut id = -1
  let classes : Array[String] = []
  let mut focus = false
  let mut hover = false
  let mut disabled = false
  let mut i = 0
  let n = s.length()
  while i < n {
    let ch = s[i]
    if ch == '.' || ch == '#' || ch == ':' {
      let start = i + 1
      let mut j = start
      while j < n && s[j] != '.' && s[j] != '#' && s[j] != ':' && s[j] != ' ' {
        j = j + 1
      }
      let tok = s[start:j].to_owned()
      if ch == '.' {
        if tok.is_empty() {
          raise BadSyntax(line~, col=i + 1, msg="empty class selector")
        }
        classes.push(tok)
      } else if ch == '#' {
        match parse_int32_strict(tok) {
          Some(v) => id = v
          None => classes.push("#\{tok}")
        }
      } else {
        match tok {
          "focus" => focus = true
          "hover" => hover = true
          "disabled" => disabled = true
          _ => raise BadSyntax(line~, col=i + 1, msg="unknown pseudo :\{tok}")
        }
      }
      i = j
    } else if ch == ' ' {
      i = i + 1
    } else {
      let start = i
      let mut j = start
      while j < n && s[j] != '.' && s[j] != '#' && s[j] != ':' && s[j] != ' ' {
        j = j + 1
      }
      name = s[start:j].to_owned()
      i = j
    }
  }
  Sel::new(name~, id~, classes~, focus~, hover~, disabled~)
}

///|
fn parse_colour(raw : String, vars : Map[String, String]) -> @style.Colour? {
  let t = tcss_trim(raw)
  let resolved = if t.has_prefix("$") {
    vars.get(t[1:].to_owned()).unwrap_or(t)
  } else {
    t
  }
  match resolved {
    "default" | "none" => Some(@style.Colour::Default)
    "black" => Some(@style.black)
    "red" => Some(@style.red)
    "green" => Some(@style.green)
    "yellow" => Some(@style.yellow)
    "blue" => Some(@style.blue)
    "magenta" => Some(@style.magenta)
    "cyan" => Some(@style.cyan)
    "white" => Some(@style.white)
    _ => Some(@style.Colour::parse(resolved)) catch { _ => None }
  }
}
