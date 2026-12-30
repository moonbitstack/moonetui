// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn md_parse(text : String) -> Array[MDFlow] {
  let blocks : Array[MDFlow] = []
  let lines = split_lines(text)
  let total = lines.length()
  let mut i = 0
  let mut para = ""
  let mut quote = ""
  while i < total {
    let raw = lines[i]
    let line = md_trim(raw)
    if line == "" {
      if para != "" {
        blocks.push(MDParagraph(para))
        para = ""
      }
      if quote != "" {
        blocks.push(MDQuote(quote))
        quote = ""
      }
      i = i + 1
      continue
    }
    if md_starts_with(line, "```") {
      if para != "" {
        blocks.push(MDParagraph(para))
        para = ""
      }
      if quote != "" {
        blocks.push(MDQuote(quote))
        quote = ""
      }
      i = i + 1
      let code : Array[String] = []
      while i < total && !md_starts_with(md_trim(lines[i]), "```") {
        code.push(lines[i])
        i = i + 1
      }
      blocks.push(MDCode(code))
      i = i + 1
      continue
    }
    match md_heading(line) {
      Some((level, head)) => {
        if para != "" {
          blocks.push(MDParagraph(para))
          para = ""
        }
        if quote != "" {
          blocks.push(MDQuote(quote))
          quote = ""
        }
        blocks.push(MDHeading(level, head))
        i = i + 1
        continue
      }
      None => ()
    }
    if md_hr(line) {
      if para != "" {
        blocks.push(MDParagraph(para))
        para = ""
      }
      if quote != "" {
        blocks.push(MDQuote(quote))
        quote = ""
      }
      blocks.push(MDRule)
      i = i + 1
      continue
    }
    if line.contains("|") &&
      i + 1 < total &&
      md_table_sep(md_trim(lines[i + 1])) is Some(_) {
      if para != "" {
        blocks.push(MDParagraph(para))
        para = ""
      }
      if quote != "" {
        blocks.push(MDQuote(quote))
        quote = ""
      }
      let head = md_split_row(line)
      let aligns = match md_table_sep(md_trim(lines[i + 1])) {
        Some(found) => found
        None => []
      }
      let rows : Array[Array[String]] = []
      i = i + 2
      while i < total {
        let body = md_trim(lines[i])
        if body == "" || !body.contains("|") {
          break
        }
        rows.push(md_split_row(body))
        i = i + 1
      }
      blocks.push(MDTable(aligns, head, rows))
      continue
    }
    if line[0] == '>' {
      if para != "" {
        blocks.push(MDParagraph(para))
        para = ""
      }
      let inner = md_trim(line[1:].to_owned())
      if quote == "" {
        quote = inner
      } else {
        quote = quote + " " + inner
      }
      i = i + 1
      continue
    }
    match md_list(line) {
      Some(MDBullet(_, item)) => {
        if para != "" {
          blocks.push(MDParagraph(para))
          para = ""
        }
        if quote != "" {
          blocks.push(MDQuote(quote))
          quote = ""
        }
        let depth = md_spaces_of(raw) / 2
        blocks.push(MDBullet(depth, item))
        i = i + 1
        continue
      }
      Some(MDNumbered(_, number, item)) => {
        if para != "" {
          blocks.push(MDParagraph(para))
          para = ""
        }
        if quote != "" {
          blocks.push(MDQuote(quote))
          quote = ""
        }
        let depth = md_spaces_of(raw) / 2
        blocks.push(MDNumbered(depth, number, item))
        i = i + 1
        continue
      }
      _ => ()
    }
    if quote != "" {
      // A paragraph after a quote closes the quote first.
      blocks.push(MDQuote(quote))
      quote = ""
    }
    if para == "" {
      para = line
    } else {
      para = para + " " + line
    }
    i = i + 1
  }
  if para != "" {
    blocks.push(MDParagraph(para))
  }
  if quote != "" {
    blocks.push(MDQuote(quote))
  }
  blocks
}

///|
fn md_number_of(text : String) -> Int32 {
  let total = text.length()
  let mut value = 0
  let mut at = 0
  while at < total && text[at] >= '0' && text[at] <= '9' {
    value = value * 10 + text[at].to_int() - 48
    at = at + 1
  }
  value
}

///|
fn md_index_of(text : String, needle : String, from : Int32) -> Int32 {
  let span = needle.length()
  let total = text.length()
  let mut at = if from < 0 { 0 } else { from }
  while at + span <= total {
    if text[at:at + span].to_owned() == needle {
      return at
    }
    at = at + 1
  }
  -1
}

///|
fn md_link_scan(text : String, from : Int32) -> (Int32, Int32)? {
  // (where `](` starts, where the matching `)` is)
  let open = md_index_of(text, "](", from)
  if open < 0 {
    return None
  }
  let end = md_index_of(text, ")", open + 2)
  if end < 0 {
    return None
  }
  Some((open, end))
}
