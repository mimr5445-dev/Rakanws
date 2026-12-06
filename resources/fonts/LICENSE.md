# Fonts

## Cairo (Cairo-Regular.ttf, Cairo-Bold.ttf)

- **Source:** `@fontsource/cairo` v5.3.0 (npm), file `cairo-arabic-{400,700}-normal.woff`
  converted to TTF (uncompressed) with `fonttools`.
- **License:** SIL Open Font License 1.1 (OFL-1.1).
- **Why:** Arabic-first studio UI. The Godot default font has no Arabic glyphs;
  Cairo ships full GSUB shaping (initial/medial/final forms + ligatures) which
  Godot's TextServer requires to render Arabic correctly.
- **Devanagari/Latin** coverage is included in the same face.

Replacing this font requires: re-check OFL compatibility, keep the file under
`resources/fonts/`, and update `scripts/studio/ui/ui_theme.gd`.
