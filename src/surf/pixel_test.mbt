// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "encode_kitty and encode_sixel emit valid framing" {
  let pixels : Array[@moonrgba.Color] = [
    @moonrgba.Color::rgb(255, 0, 0),
    @moonrgba.Color::rgb(0, 255, 0),
    @moonrgba.Color::rgb(0, 0, 255),
    @moonrgba.Color::rgb(255, 255, 0),
  ]
  let img = @surf.PixelImage::from_rgba(2, 2, pixels)
  let kitty = @surf.encode_kitty(img, 4, 2, id=7)
  assert_true(kitty.has_prefix("\u{1b}_Ga=T,f=32,s=2,v=2,c=4,r=2,i=7,m=0;"))
  assert_true(kitty.has_suffix("\u{1b}\\"))
  let sixel = @surf.encode_sixel(img, max_colors=8)
  assert_true(sixel.has_prefix("\u{1b}Pq"))
  assert_true(sixel.has_suffix("\u{1b}\\"))
}

///|
test "render_sextant and render_halfblock stay bounded to cols x rows" {
  let pixels : Array[@moonrgba.Color] = [
    @moonrgba.Color::rgb(255, 0, 0),
    @moonrgba.Color::rgb(0, 255, 0),
    @moonrgba.Color::rgb(0, 0, 255),
    @moonrgba.Color::rgb(255, 255, 255),
  ]
  let img = @surf.PixelImage::from_rgba(2, 2, pixels)
  let sex = @surf.render_sextant(img, 5, 3)
  assert_eq(sex.length(), 3)
  for row in sex {
    assert_eq(row.cell_length(), 5)
  }
  let hb = @surf.render_halfblock(img, 5, 3)
  assert_eq(hb.length(), 3)
  for row in hb {
    assert_eq(row.cell_length(), 5)
  }
  assert_true(
    @surf.render_pixel(img, 4, 2, @surf.PixelProto::Kitty).has_prefix(
      "\u{1b}_G",
    ),
  )
  assert_true(
    @surf.render_pixel(img, 4, 2, @surf.PixelProto::Sixel).has_prefix(
      "\u{1b}Pq",
    ),
  )
  assert_true(
    @surf.render_pixel(img, 4, 2, @surf.PixelProto::Sextant).length() > 0,
  )
}
