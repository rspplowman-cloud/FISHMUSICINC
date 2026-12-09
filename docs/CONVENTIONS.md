# Conventions

House rules that keep this repository clean. When adding anything, follow these.

[← Back to README](../README.md)

---

## Where things go

| Path | Holds |
|---|---|
| `README.md` | The front door: who we are, and links to everything else. Keep it short. |
| `docs/` | One topic per file. Each file links back to the README. |
| `.gitignore` | OS and editor clutter that must never be committed. |
| `.editorconfig` | Formatting rules every editor applies automatically. |
| `.gitattributes` | Line-ending rules so files look the same on every machine. |

## Naming

- Documentation files: `UPPERCASE.md` (e.g. `LICENSING.md`).
- Directories: `lowercase`, no spaces (e.g. `docs/`).
- No spaces in any file name. Use `-` between words.

## Rules

1. **One source of truth.** Each fact lives in exactly one file. Other files link to it — never copy it.
2. **No empty folders.** A directory is created when its first real file arrives.
3. **Every new doc gets a row** in the README's directory map.
4. **Commit messages** start with a type: `docs:`, `chore:`, `feat:`, `fix:`.
5. **Doctrine changes** (`docs/DOCTRINE.md`) need RSP_001's explicit sign-off.
