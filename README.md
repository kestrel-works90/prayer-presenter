# Prayer Presenter

A desktop presenter for Coptic Orthodox liturgy slides, built with Godot 4.4.1.
It shows the prayers in the layout of the source PowerPoint decks: Arabic on the right,
Coptic in Arabic letters on the left, an optional Coptic line above, and one divider
per row that can be dragged. Text size is set in points per language, sections can be
chosen by date, and the interface works in English or Arabic.

**The Windows build has never been run on Windows.** Everything below was developed and
tested on Linux. Treat the `.exe` in Releases as untested.

## What is in this repository

- `main.gd`, `calendar.gd`, `lines_ctl.gd`, `main.tscn`, `project.godot` - the app
- `importer.py` - converts source `.pptx` decks into prayer packs (JSON)
- `build_library.py`, `reindex.py` - build and index a library of packs
- `seasons.json` - the calendar rules (Coptic date to folder mapping)
- `export_presets.cfg` - the Godot export preset used for the Windows build
- `data.json` - a two-row placeholder pack so the project runs from a fresh checkout
- `library/` - the prayer library as plain-text JSON packs (about 880 packs, 81 MB
  unpacked) with `index.json`. Text only: no slides, no images, no fonts. The same
  folder is attached to the Release as `PrayerPresenter_library_text.zip`.

Not in this repository, on purpose:

- The source PowerPoint decks and any images from them.

## Fonts

Both fonts are bundled in the app, so nothing needs to be installed.

- **Arabic:** Noto Naskh Arabic, SIL Open Font License. `fonts/arabic.ttf`, `fonts/OFL.txt`.
  HCOC free font download (https://copticheritage.org/library/coptic-fonts/), also offered at
  https://coptologia.com/product/coptic-font-avva-shenouda/ and
  https://fontineed.com/font/CS_Avva_Shenouda. Its embedded copyright line reads
  "Revised by Coptic Font Standard Project, 2002 ... All rights reserved"; the original
  author is unknown and no license text exists. If you are a rights holder and object,
  open an issue and the file will be removed.
- If the bundled Coptic font is missing, the app uses an installed CS font family

Details: `FONTS.md`.

## Using the library

Download `PrayerPresenter_library_text.zip` from Releases (or use the `library/` folder
of this repository), unpack it, run the app, press L and choose the folder that holds
`index.json`.

## Running from source

1. Install Godot 4.4.1 (standard, not .NET).
2. Open the project folder in Godot.
3. Press Play. The placeholder pack shows a title and one row.

To build a library from your own decks, put the decks in a folder tree and run
`python importer.py` and then `python build_library.py` (see the comments at the top of
each script for the arguments they take).

## Controls

Defaults, all remappable in Settings:

| Action | Keys |
| --- | --- |
| Next page | Down, Left, Page Down, Space, Enter, left click, wheel down |
| Previous page | Up, Right, Page Up, Backspace, wheel up |
| Open a pack | O |
| Library / service | L |
| Paste prayer text | P |
| Edit mode | E |
| Settings | S |
| Full screen | F11 or F |

Left arrow advances because the decks are right-to-left, as PowerPoint behaves with an
Arabic deck.

## Text size

Each language has its own size in points, as PowerPoint shows it, with A-/A+ stepping
through standard sizes. Defaults at 1080p: Arabic 60 pt, Coptic in Arabic letters 60 pt,
Coptic 28 pt.

## Status

- Linux: developed and tested here.
- Windows: exported, never run on Windows. Reports welcome.
- The interface language is English or Arabic; more languages can be added.

## Roadmap

- Hymn jump buttons: read the source decks' shape hyperlinks and make the boxes at the
  bottom of a slide clickable, jumping to the linked slide.
- Editable text: edit any row outside fullscreen, with edits layered over the read-only
  library as a profile that can be exported and shared.
- More profiles per user, per-row operator notes.
- Text colour per speaker and per language, background colour, and a background image
  chosen from the device.
- More interface languages.
- Windows verification.

## Coptic text
Coptic is drawn from Unicode text with CSU Avva Shenouda (default) or Noto Sans Coptic, chosen in Settings. Library rows carry `cop_u` converted by `cs2u.py` from the CS encoding. Rows with characters that could not be mapped are listed in the review list (edit mode). The mapping was built by eye and phonetics and has no independent verification yet. See FONTS.md for credits.

The row editor (Edit mode, then Edit text on a row) has a Coptic field with its own keyboard: an on-screen panel with the same letter placement as the Gboard Coptic keyboard, and an optional physical-key layer where QWERTY keys type Coptic (q=ⲑ, w=ⲱ, e=ⲉ, ... , [=ⲝ, ]=ϣ, ;=ϯ, '=ϩ, \=ϧ, ,=ⲋ, .=jinkim; Shift for capitals). Pasted Unicode Coptic is accepted as is.
