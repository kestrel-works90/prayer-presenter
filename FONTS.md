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
