// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "I18n negotiates locale, formats PO/FTL catalogs, and pluralizes" {
  let en = @mooni18n.Locale::parse("en-US")
  let zh = @mooni18n.Locale::parse("zh-CN")
  let cat = @mooni18n.MapCatalog::new()
  cat.insert(en, "status", "Connected to {host}")
  cat.insert(zh, "status", "已连接至 {host}")
  cat.insert(en, "help_only", "Press q to quit")
  cat.insert_plural(en, "rows", @mooni18n.PluralCategory::One, "{count} row")
  cat.insert_plural(en, "rows", @mooni18n.PluralCategory::Other, "{count} rows")
  cat.insert_plural(zh, "rows", @mooni18n.PluralCategory::Other, "{count} 行")

  let ui = @app.I18n::new(cat, [en, zh], en)
  assert_eq(ui.negotiate("zh-CN,en-US;q=0.7").to_tag(), "zh-CN")
  assert_eq(
    ui.t("status", args=Map([("host", "db.local")])),
    "已连接至 db.local",
  )
  assert_eq(ui.plural("rows", 42), "42 行")
  assert_eq(ui.t("help_only"), "Press q to quit")
  assert_eq(ui.t("missing.key"), "missing.key")

  ui.set_locale(en)
  assert_eq(ui.plural("rows", 1), "1 row")
  assert_eq(ui.plural("rows", 2), "2 rows")
}
