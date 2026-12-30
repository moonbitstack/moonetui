// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// One row of a listing, as the caller hands it over. This library never
/// touches a file system: whatever walks the directories is the caller's, and
/// what it finds comes in as this.
#derive(Eq, Debug)
pub(all) struct FileEntry {
  name : String
  dir : Bool
  size : Int32
}

///|
pub fn FileEntry::new(
  name : String,
  dir~ : Bool = false,
  size~ : Int32 = 0,
) -> FileEntry {
  { name, dir, size, }
}

///|
pub fn FileEntry::is_dir(self : FileEntry) -> Bool {
  self.dir
}

///|
/// Whether to open something that is there, or to name something to write.
#derive(Eq, Debug)
pub(all) enum FileMode {
  Open
  Save
}

///|
pub fn FileMode::confirm(self : FileMode) -> String {
  match self {
    Open => "Open"
    Save => "Save"
  }
}

///|
/// A listing, a name and two buttons: the dialog that opens or saves a file.
///
/// The entries come from the caller and the caller is told when one is
/// entered, so the walking of directories stays outside this library. The
/// arrows move through the listing, Enter goes into a directory or takes the
/// file named, Escape closes without answering, and a second click on an
/// entry already highlighted goes into it.
pub struct FileDialog {
  mut title : String
  mode : FileMode
  mut path : String
  mut entries : Array[FileEntry]
  mut filter : String
  mut name : String
  mut highlighted : Int32
  mut offset : Int32
  mut seen : Int32
  mut follow : Bool
  mut answered : Int32
  mut focused : Bool
  style : @style.Style
  border_style : @style.Style
  title_style : @style.Style
  dir_style : @style.Style
  size_style : @style.Style
  highlight : @style.Style
  blurred_highlight : @style.Style
  field_style : @style.Style
}

///|
pub fn FileDialog::new(
  title~ : String = "",
  path~ : String = "",
  entries~ : Array[FileEntry] = [],
  mode~ : FileMode = Open,
  filter~ : String = "",
  name~ : String = "",
  style~ : @style.Style = @style.default,
  border_style~ : @style.Style = @style.default,
  title_style~ : @style.Style = @style.Style::new(bold=true),
  dir_style~ : @style.Style = @style.Style::new(fg=@style.cyan, bold=true),
  size_style~ : @style.Style = @style.Style::new(dim=true),
  highlight~ : @style.Style = @style.Style::new(reverse=true),
  blurred_highlight~ : @style.Style = @style.Style::new(dim=true, reverse=true),
  field_style~ : @style.Style = @style.Style::new(reverse=true),
) -> FileDialog {
  let dialog : FileDialog = {
    title,
    mode,
    path,
    entries,
    filter,
    name,
    highlighted: -1,
    offset: 0,
    seen: 0,
    follow: true,
    answered: -1,
    focused: false,
    style,
    border_style,
    title_style,
    dir_style,
    size_style,
    highlight,
    blurred_highlight,
    field_style,
  }
  dialog.retitle()
  dialog.first_shown()
  dialog
}

///|
pub fn FileDialog::title(self : FileDialog) -> String {
  self.title
}

///|
pub fn FileDialog::set_title(self : FileDialog, title : String) -> Unit {
  self.title = title
}

///|
/// The listing to show, as the caller found it.
pub fn FileDialog::set_entries(
  self : FileDialog,
  entries : Array[FileEntry],
) -> Unit {
  self.entries = entries
  self.first_shown()
}

///|
/// Where the listing was found, as the caller names it.
pub fn FileDialog::set_path(self : FileDialog, path : String) -> Unit {
  self.path = path
}

///|
pub fn FileDialog::path(self : FileDialog) -> String {
  self.path
}

///|
/// Only entries whose name ends this way are listed; directories always are.
pub fn FileDialog::set_filter(self : FileDialog, filter : String) -> Unit {
  self.filter = filter
  self.first_shown()
}

///|
pub fn FileDialog::filter(self : FileDialog) -> String {
  self.filter
}

///|
/// The name to write, which the caller can fill from a listing too.
pub fn FileDialog::set_name(self : FileDialog, name : String) -> Unit {
  self.name = name
}

///|
pub fn FileDialog::name(self : FileDialog) -> String {
  self.name
}

///|
/// The whole answer: the path the caller gave joined to the name.
pub fn FileDialog::value(self : FileDialog) -> String {
  if self.path.length() == 0 {
    return self.name
  }
  if self.path[self.path.length() - 1] == '/' {
    return self.path + self.name
  }
  self.path + "/" + self.name
}

///|
/// The entry highlighted, if the listing has one.
pub fn FileDialog::selected(self : FileDialog) -> FileEntry? {
  match self.shown().iter().nth(self.highlighted) {
    Some(index) => Some(self.entries[index])
    None => None
  }
}

///|
/// The button taken, if any has been.
pub fn FileDialog::chosen(self : FileDialog) -> Int32? {
  if self.answered >= 0 && self.answered < 2 {
    Some(self.answered)
  } else {
    None
  }
}

///|
pub fn FileDialog::is_answered(self : FileDialog) -> Bool {
  self.answered >= 0
}

///|
pub fn FileDialog::buttons(self : FileDialog) -> Array[String] {
  [self.mode.confirm(), "Cancel"]
}

///|
pub impl Widget for FileDialog with fn render_line(self, row, size) {
  if size.width < 2 || size.height < 2 {
    return @strip.Strip::blank(size.width, self.style)
  }
  if row == 0 || row == size.height - 1 {
    return frame_edge(
      size,
      self.title,
      self.border_style,
      self.title_style,
      top=row == 0,
    )
  }
  let inner_w = size.width - 2
  let inner_h = size.height - 2
  let at = row - 1
  let shown = self.shown()
  let rows = at_least_zero(inner_h - 3)
  self.seen = rows
  let body = if at == 0 {
    @strip.Strip::of(" " + clip_to(self.path, inner_w - 2), self.title_style).pad_to(
      inner_w,
      self.style,
    )
  } else if inner_h > 1 && at == inner_h - 1 {
    button_row(self.buttons(), 0, inner_w, self.style, self.highlight)
  } else if inner_h > 2 && at == inner_h - 2 {
    self.name_row(inner_w)
  } else {
    let at_entry = at - 1
    let index = match shown.iter().nth(self.offset + at_entry) {
      Some(found) => found
      None => -1
    }
    if index < 0 || at_entry >= rows {
      @strip.Strip::blank(inner_w, self.style)
    } else {
      self.entry_row(self.entries[index], index, inner_w)
    }
  }
  @strip.Strip::join([
    @strip.Strip::of("│", self.border_style),
    body.pad_to(inner_w, self.style),
    @strip.Strip::of("│", self.border_style),
  ])
}

///|
pub impl Widget for FileDialog with fn hint(self, size) {
  let shown = self.shown().length()
  let listed = if shown < 10 { shown } else { 10 }
  @geom.Size::new(size.width, smallest(listed + 5, size.height))
}

///|
pub impl Widget for FileDialog with fn handle(self, ctx, msg) {
  self.seen = at_least_zero(ctx.size.height - 5)
  match msg {
    Focus(gained) => {
      self.focused = gained
      ctx.repaint()
      true
    }
    Key(key) => self.key(ctx, key)
    Mouse(mouse) =>
      match mouse.kind {
        Down => {
          ctx.emit(TakeFocus(id=ctx.id))
          let at = mouse.y - 1
          let inner_h = ctx.size.height - 2
          if ctx.size.height >= 3 && mouse.y == ctx.size.height - 2 {
            match
              button_at(
                self.buttons(),
                at_least_zero(ctx.size.width - 2),
                mouse.x - 1,
              ) {
              Some(index) => self.choose(index, ctx)
              None => ()
            }
          } else if at >= 1 && at <= inner_h - 3 {
            let shown = self.shown()
            match shown.iter().nth(self.offset + at - 1) {
              Some(index) =>
                if index == self.shown_index() {
                  self.enter(index, ctx)
                } else {
                  self.move_to(index, ctx) |> ignore
                }
              None => ()
            }
          }
          true
        }
        ScrollUp =>
          if self.offset > 0 {
            self.offset = self.offset - 1
            self.follow = false
            ctx.repaint()
            true
          } else {
            false
          }
        ScrollDown =>
          if self.offset < self.max_offset() {
            self.offset = self.offset + 1
            self.follow = false
            ctx.repaint()
            true
          } else {
            false
          }
        _ => false
      }
    _ => false
  }
}
