# Agent instructions

Every coding agent (Codex, Gemini, Cursor, Copilot, Claude) follows `CLAUDE.md` in this folder: structure, house
components and UI rules. Read it before changing the app; it is the one source, kept current, so nothing is repeated
here.

The rules agents break most often (details in `CLAUDE.md`):

- Sheets: a form you type into and save (edit name, review, report reason, owner edits) uses
  `showBaseSheet(floating: false)`, Material's standard sheet. Every other sheet (menus, choices, info, pickers whose
  search box only filters a list) is the floating sheet, the default. Never call `showModalBottomSheet` directly.
- Page titles are the handwritten `NotebookTitle`. Dialogs are `showBaseDialog`, a ⋮ opens `showActionSheet`.
- Page transitions: the standard fade-forwards everywhere; the book page turn only on the sign-in pages.
- Every string in both `lib/l10n/app_en.arb` and `app_ms.arb`. Sizes from `app_theme_constant.dart`.
