// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A styled byte/UTF-16 span within a single source line.
#derive(Eq, Debug)
pub(all) struct Token {
  start : Int32
  len : Int32
  style : @style.Style
}

///|
pub extend Token with Debug::{to_repr}

///|
pub extend Token with Eq::{equal, not_equal}

///|
/// Open lexical highlighting contract pluggable into `CodeView`.
pub(open) trait Highlighter {
  fn highlight(Self, String) -> Array[Token]
}

///|
/// Default no-op highlighter that leaves source text unstyled.
pub struct PlainHighlighter {}

///|
pub fn PlainHighlighter::new() -> PlainHighlighter {
  PlainHighlighter::{ }
}

///|
pub impl Highlighter for PlainHighlighter with fn highlight(_self, _line) {
  []
}

///|
pub extend PlainHighlighter with Highlighter::{highlight}

///|
/// Simple keyword/comment/string/number highlighter with configurable styles.
pub struct KeywordHighlighter {
  keywords : Array[String]
  line_comment : String
  kw_style : @style.Style
  str_style : @style.Style
  comment_style : @style.Style
  num_style : @style.Style
}

///|
pub fn KeywordHighlighter::new(
  keywords : Array[String],
  line_comment~ : String = "//",
  kw_style~ : @style.Style = @style.Style::new(fg=@style.cyan, bold=true),
  str_style~ : @style.Style = @style.Style::new(fg=@style.green),
  comment_style~ : @style.Style = @style.Style::new(
    fg=@style.bright_black,
    italic=true,
  ),
  num_style~ : @style.Style = @style.Style::new(fg=@style.yellow),
) -> KeywordHighlighter {
  { keywords, line_comment, kw_style, str_style, comment_style, num_style, }
}

///|
pub fn KeywordHighlighter::moonbit() -> KeywordHighlighter {
  KeywordHighlighter::new([
    "fn", "let", "mut", "pub", "struct", "enum", "trait", "impl", "match", "if",
    "else", "for", "while", "return", "true", "false", "try", "catch", "raise", "suberror",
    "type", "guard", "extend",
  ])
}

///|
fn is_ident_byte(code : Int32) -> Bool {
  (code >= 48 && code <= 57) ||
  (code >= 65 && code <= 90) ||
  (code >= 97 && code <= 122) ||
  code == 95
}

///|
pub impl Highlighter for KeywordHighlighter with fn highlight(self, line) {
  let out : Array[Token] = []
  let len = line.length()
  let mut i = 0
  while i < len {
    if !self.line_comment.is_empty() &&
      i + self.line_comment.length() <= len &&
      line[i:i + self.line_comment.length()].to_owned() == self.line_comment {
      out.push({ start: i, len: len - i, style: self.comment_style, })
      break
    }
    let ch = line[i].to_int()
    if ch == 34 || ch == 39 {
      let quote = ch
      let start = i
      i = i + 1
      while i < len {
        let c = line[i].to_int()
        if c == 92 && i + 1 < len {
          i = i + 2
          continue
        }
        i = i + 1
        if c == quote {
          break
        }
      }
      out.push({ start, len: i - start, style: self.str_style, })
      continue
    }
    if ch >= 48 && ch <= 57 {
      let start = i
      while i < len && is_ident_byte(line[i].to_int()) {
        i = i + 1
      }
      out.push({ start, len: i - start, style: self.num_style, })
      continue
    }
    if is_ident_byte(ch) {
      let start = i
      while i < len && is_ident_byte(line[i].to_int()) {
        i = i + 1
      }
      let word = line[start:i].to_owned()
      let mut hit = false
      for kw in self.keywords {
        if kw == word {
          hit = true
          break
        }
      }
      if hit {
        out.push({ start, len: i - start, style: self.kw_style, })
      }
      continue
    }
    i = i + 1
  }
  out
}

///|
pub extend KeywordHighlighter with Highlighter::{highlight}

///|
/// Read-only syntax-highlighted code viewer with incremental per-line caching.
pub struct CodeView {
  mut lines : Array[String]
  mut cache : Array[Array[Token]?]
  mut highlighter : &Highlighter
  mut offset_y : Int32
  mut offset_x : Int32
  show_line_numbers : Bool
  style : @style.Style
  gutter_style : @style.Style
}

///|
pub fn CodeView::new(
  text~ : String = "",
  highlighter~ : &Highlighter = PlainHighlighter::new(),
  show_line_numbers~ : Bool = true,
  style~ : @style.Style = @style.default,
  gutter_style~ : @style.Style = @style.Style::new(dim=true),
) -> CodeView {
  let lines = line_pieces(text)
  let cache : Array[Array[Token]?] = Array::make(lines.length(), Option::None)
  {
    lines,
    cache,
    highlighter,
    offset_y: 0,
    offset_x: 0,
    show_line_numbers,
    style,
    gutter_style,
  }
}

///|
pub fn CodeView::set_text(self : CodeView, text : String) -> Unit {
  self.lines = line_pieces(text)
  self.cache = Array::make(self.lines.length(), Option::None)
  self.offset_y = 0
  self.offset_x = 0
}

///|
pub fn CodeView::set_highlighter(
  self : CodeView,
  highlighter : &Highlighter,
) -> Unit {
  self.highlighter = highlighter
  self.cache = Array::make(self.lines.length(), Option::None)
}

///|
pub fn CodeView::line_count(self : CodeView) -> Int32 {
  self.lines.length()
}

///|
pub fn CodeView::tokens_for(self : CodeView, row : Int32) -> Array[Token] {
  if row < 0 || row >= self.lines.length() {
    return []
  }
  match self.cache[row] {
    Some(toks) => toks
    None => {
      let toks = self.highlighter.highlight(self.lines[row])
      self.cache[row] = Some(toks)
      toks
    }
  }
}

///|
fn CodeView::gutter_width(self : CodeView) -> Int32 {
  if !self.show_line_numbers {
    return 0
  }
  let mut digits = 1
  let mut n = self.lines.length()
  while n >= 10 {
    n = n / 10
    digits = digits + 1
  }
  digits + 2
}

///|
fn CodeView::styled_line(self : CodeView, row : Int32) -> @strip.Strip {
  let line = self.lines[row]
  let toks = self.tokens_for(row)
  if toks.length() == 0 {
    return @strip.Strip::of(line, self.style)
  }
  let segs : Array[@strip.Strip] = []
  let mut pos = 0
  let len = line.length()
  for tok in toks {
    if tok.start > pos && tok.start <= len {
      segs.push(@strip.Strip::of(line[pos:tok.start].to_owned(), self.style))
    }
    let end = if tok.start + tok.len < len { tok.start + tok.len } else { len }
    if tok.start >= pos && end > tok.start {
      segs.push(
        @strip.Strip::of(
          line[tok.start:end].to_owned(),
          self.style.merge(tok.style),
        ),
      )
      pos = end
    }
  }
  if pos < len {
    segs.push(@strip.Strip::of(line[pos:len].to_owned(), self.style))
  }
  @strip.Strip::join(segs)
}

///|
pub impl Widget for CodeView with fn render_line(self, row, size) {
  let gutter = self.gutter_width()
  let text_w = size.width - gutter
  if size.width <= 0 || text_w < 0 {
    return @strip.Strip::blank(size.width, self.style)
  }
  let y = self.offset_y + row
  if y < 0 || y >= self.lines.length() {
    return @strip.Strip::blank(size.width, self.style)
  }
  let body = self
    .styled_line(y)
    .crop(self.offset_x, self.offset_x + text_w)
    .pad_to(text_w, self.style)
  if gutter == 0 {
    return body
  }
  let number = "\{y + 1}"
  let pad = gutter - 1 - number.length()
  @strip.Strip::join([
    @strip.Strip::blank(pad, self.gutter_style),
    @strip.Strip::of(number, self.gutter_style),
    @strip.Strip::blank(1, self.gutter_style),
    body,
  ])
}

///|
pub impl Widget for CodeView with fn hint(self, _size) {
  let mut widest = 0
  for line in self.lines {
    let w = @strip.str_cells(line)
    if w > widest {
      widest = w
    }
  }
  @geom.Size::new(widest + self.gutter_width(), self.lines.length())
}

///|
pub impl Widget for CodeView with fn handle(self, ctx, msg) {
  match msg {
    Mouse(m) =>
      match m.kind {
        ScrollUp => {
          self.offset_y = if self.offset_y > 0 { self.offset_y - 1 } else { 0 }
          ctx.repaint()
          true
        }
        ScrollDown => {
          let max_y = if self.lines.length() > ctx.size.height {
            self.lines.length() - ctx.size.height
          } else {
            0
          }
          self.offset_y = clamp(self.offset_y + 1, 0, max_y)
          ctx.repaint()
          true
        }
        _ => false
      }
    _ => false
  }
}

///|
pub impl Widget for CodeView with fn focusable(_self) {
  true
}

///|
pub extend CodeView with Widget::{focusable, handle, hint, render_line}
