// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Terminal UI internationalization helper backed by `@mooni18n.Catalog`,
/// providing BCP 47 locale negotiation, fallback-locale resolution, CLDR
/// cardinal pluralization, and ICU message formatting.
pub struct I18n {
  catalog : &@mooni18n.Catalog
  mut locale : @mooni18n.Locale
  supported : Array[@mooni18n.Locale]
  fallback : @mooni18n.Locale
}

///|
pub fn I18n::new(
  catalog : &@mooni18n.Catalog,
  supported : Array[@mooni18n.Locale],
  fallback : @mooni18n.Locale,
) -> I18n {
  let initial = if supported.is_empty() { fallback } else { supported[0] }
  { catalog, locale: initial, supported, fallback, }
}

///|
pub fn I18n::locale(self : I18n) -> @mooni18n.Locale {
  self.locale
}

///|
pub fn I18n::set_locale(self : I18n, locale : @mooni18n.Locale) -> Unit {
  self.locale = locale
}

///|
pub fn I18n::negotiate(
  self : I18n,
  accept_language : String,
) -> @mooni18n.Locale {
  let chosen = @mooni18n.negotiate_locale(
    accept_language,
    self.supported,
    self.fallback,
  )
  self.locale = chosen
  chosen
}

///|
fn resolve_entry(
  catalog : &@mooni18n.Catalog,
  locale : @mooni18n.Locale,
  fallback : @mooni18n.Locale,
  key : String,
  count : Int32?,
) -> String {
  match count {
    Some(n) => {
      let cat = @mooni18n.cardinal(locale, n)
      match catalog.lookup_plural(locale, key, cat) {
        Some(hit) => hit
        None =>
          match catalog.lookup(locale, key) {
            Some(hit) => hit
            None => {
              let fb_cat = @mooni18n.cardinal(fallback, n)
              match catalog.lookup_plural(fallback, key, fb_cat) {
                Some(hit) => hit
                None => catalog.lookup(fallback, key).unwrap_or(key)
              }
            }
          }
      }
    }
    None =>
      match catalog.lookup(locale, key) {
        Some(hit) => hit
        None => catalog.lookup(fallback, key).unwrap_or(key)
      }
  }
}

///|
/// Translates `key` in the current locale (falling back to `fallback` then
/// `key`) and formats arguments via `@mooni18n.format_icu`.
pub fn I18n::t(
  self : I18n,
  key : String,
  args~ : Map[String, String] = Map([]),
  count~ : Int32? = None,
) -> String {
  let tpl = resolve_entry(self.catalog, self.locale, self.fallback, key, count)
  let merged : Map[String, String] = Map([])
  for k, v in args {
    merged[k] = v
  }
  match count {
    Some(n) => if !merged.contains("count") { merged["count"] = n.to_string() }
    None => ()
  }
  @mooni18n.format_icu(self.locale, tpl, merged, count~)
}

///|
/// Shorthand for pluralized translation with `count`.
pub fn I18n::plural(
  self : I18n,
  key : String,
  count : Int32,
  args~ : Map[String, String] = Map([]),
) -> String {
  self.t(key, args~, count=Some(count))
}
