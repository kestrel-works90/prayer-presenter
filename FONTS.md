# Fonts

All bundled fonts are under the SIL Open Font License 1.1. The licence texts are in fonts/.

## Coptic (default): CSU Avva Shenouda
- Author: minagirgis1 (CSU Avva Shenouda Project Authors)
- Source: https://github.com/Tasgeel-MediaWorks/csu-avva-shenouda
- Licence: OFL 1.1 (fonts/OFL-CSUAvvaShenouda.txt)
- As stated by the author in the google/fonts request (issue #11238, not yet accepted there): the Coptic glyphs are hand-drawn; the Latin and Greek glyphs are based on Tinos (Apache 2.0) with permission; AI assistants helped with technical preparation and four non-Coptic glyphs.

## Coptic (fallback): Noto Sans Coptic
- The Noto Project Authors, https://github.com/notofonts/coptic, OFL 1.1 (fonts/OFL-NotoSansCoptic.txt)

## Arabic: Noto Naskh Arabic
- The Noto Project Authors, https://github.com/notofonts/arabic, OFL 1.1 (fonts/OFL-NotoNaskhArabic.txt)

## Legacy CS fonts
No CS (Coptic Font Standard) font is bundled. The library keeps the original CS-encoded text (field `cop`) as data, plus a Unicode conversion (`cop_u`, made by cs2u.py). The "legacy" face in Settings draws the old text with a CS font already installed on your computer.

## v0.46 glyph patch (Dec 1, 2026)
To match the liturgical letter-shape reference (copticforall.com Level-1 summary), four glyphs in CSUAvvaShenouda-Regular.ttf were adjusted:
- Ghamma (U+2C84/U+2C85) and Yota (U+2C92/U+2C93): outlines replaced with the reference shapes, scaled to this font's cap height / x-height.
- Sou (U+2C8A/U+2C8B): a flat bar was added above the letter (the reference's wavy top stroke is rendered as the flat bar used in church books).
All other letters unchanged. The presenter and both on-screen keyboards use this font, so the patch applies everywhere Coptic is shown.
