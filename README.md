<p align="center"><img src="docs/logo.png" width="160" alt="GNote++ logo"></p>

# GNote++ — Markdown and code editor for macOS

[![Latest release](https://img.shields.io/github/v/release/jcubillosz/gnote-plus-plus)](https://github.com/jcubillosz/gnote-plus-plus/releases/latest)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-native-black)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-green)](LICENSE)
[![Donate with PayPal](https://img.shields.io/badge/Donate-PayPal-0070ba)](https://www.paypal.com/ncp/payment/ARSKH5DQC8WAL)

**English** · [Español](#español) · [Website](https://jcubillosz.github.io/gnote-plus-plus/)

GNote++ is a free, open-source **Markdown and code editor for Mac**, built on
the source code of [Notepad++](https://notepad-plus-plus.org/). Write **AI
prompts, docs and web content** with a live preview and **Mermaid diagrams**,
on top of the [Scintilla](https://www.scintilla.org/) editing engine and the
syntax highlighting of every Notepad++ language. A native SwiftUI app — no
Wine, no emulation. Signed and notarized by Apple.

**[Download GNote++ for macOS (.dmg)](https://github.com/jcubillosz/gnote-plus-plus/releases/latest)**

![GNote++ Markdown editor with live preview, Mermaid flowchart, GitHub alert, task list and document outline](docs/screenshots/markdown-mermaid.png)

## Who it's for

- **Prompt engineers** — system prompts, prompt libraries, `CLAUDE.md` and
  `AGENTS.md` are Markdown. See them rendered as you write, navigate them from
  the outline, sketch agent flows in Mermaid, and lock a finished prompt
  against accidental edits.
- **Web and content editors** — posts and pages for Markdown-based sites;
  pasted images are saved next to the file; GitHub-style preview.
- **Technical writers** — READMEs, runbooks and docs with alerts, task lists,
  diagrams (PNG/SVG export) and PDF export.
- **Developers** — every Notepad++ language, regex search, find in files,
  multi-cursor editing, minimap.

## Markdown, done properly

- **Editor, split or preview-only view**; double-click the preview to jump to
  the source line.
- **GitHub Flavored Markdown**: tables, task lists you can tick in the preview,
  alerts (`> [!NOTE]`, `[!WARNING]`…), strikethrough, autolinks.
- **Mermaid diagrams** (flowchart, sequence, class, state, Gantt, pie, mind
  map…) with templates; export as PNG or SVG.
- **Formatting toolbar, compact or large**: the large one works like a word
  processor — big icons with labels, dropdowns with live samples (heading
  sizes, list types, alert colours) and a grid to pick the table size.
  Links, highlight, keyboard keys, footnotes, collapsible sections; ⌘B, ⌘I,
  ⌘K.
- Syntax-highlighted code blocks in the preview, list continuation, table
  formatting (⌥⌘T), image paste and drag-and-drop.
- Heading outline in the sidebar; print and PDF export; spell checker (English
  and Spanish).
- **Private by design**: the preview runs no JavaScript and diagrams render
  offline.

![Markdown editor in light mode with the large formatting toolbar, live preview and Mermaid diagram](docs/screenshots/markdown-light.png)

## And a full code editor

- **Syntax highlighting** for every language Notepad++ supports, with its same
  definitions; 20+ Notepad++ color themes, one for light and one for dark mode,
  and the interface follows the theme colors.
- Bookmarks, code folding, change history, brace and tag matching, smart
  highlight, **multi-cursor and column editing**, autocompletion, line
  operations, function list, **minimap**.
- **Auto-indent** as you type (braces, Python, HTML/XML), **reindent** a file
  or selection, and closing brackets that step over instead of doubling.
- **Format and minify JSON** (key order preserved), **format XML**, MD5/SHA
  hashes and Base64 in the Tools menu.
- **Find and replace** with regular expressions, plus **find in files** across a
  folder.
- **Encoding and line-ending detection** (UTF-8, Latin-1, CRLF…) preserved on
  save; tabs, file tree, session restore, reload of files changed on disk.
- **Large files** (logs, dumps of hundreds of MB) open as plain text with the
  heavy features off; **convert to another encoding** (Latin-1 → UTF-8…);
  **export and import settings**, snippets and macros.
- Interface in English and Spanish; automatic updates.

![GNote++ code editor on macOS with file tree, tabs, syntax highlighting and minimap](docs/screenshots/editor.png)

![Solarized Light theme: the editor, tabs and sidebar take the theme colors](docs/screenshots/themes.png)

![A 14 MB server log opened in large file mode: plain text, "Large file" in the status bar](docs/screenshots/large-file.png)

![Find with highlight-all: every match marked in the code, dark theme](docs/screenshots/highlights.png)

![Find in files: search results grouped by file in the sidebar](docs/screenshots/find-in-files.png)

## Tools for developers

- **Compare files** side by side with in-line changes: against the last git
  commit, the saved version or another tab.
- **Git built in**: added/modified/deleted lines in the gutter (click to revert
  a block), file status in the tree, inline blame.
- **Command palette** (⇧⌘P) and **Quick Open** (⌘T) with fuzzy search,
  `:line`, `@symbol` and project-wide symbols.
- **Replace in files**, **snippets** with Tab, **macros**, clipboard history,
  column editor and continuous backup of unsaved changes.
- **Web**: HTML live preview, Emmet, tag auto-close and rename, CSS color
  swatches, JWT/URL/HTML entity/timestamp tools.
- `.editorconfig`, external formatters (Prettier, Black, swift-format…),
  breadcrumbs, sticky scroll, a live **regex tester** and a **CSV/TSV table
  view**.

![Side-by-side file comparison with in-line differences highlighted](docs/screenshots/compare.png)

![Command palette listing menu commands with their shortcuts](docs/screenshots/command-palette.png)

![CSV file shown as a sortable table next to the source](docs/screenshots/csv-table.png)

## How it differs from Notepad++

| | Notepad++ | GNote++ |
|---|---|---|
| Runs on | Windows | macOS, native app |
| Markdown | Syntax highlighting; preview via third-party plugins | Built-in live preview, Mermaid, outline, toolbar, PDF export |
| Languages and themes | Notepad++ definitions | The same definitions and themes |
| Editing engine | Scintilla | Scintilla |
| License | GPL-3.0, free | GPL-3.0, free |

GNote++ is not affiliated with or endorsed by Notepad++.

## What's new in 1.7.0

- **Large files:** files over 50 MB (configurable in Settings → Editor) open as
  plain text without the heavy features — highlighting, word wrap, minimap,
  spell checker, git, outline, continuous backup — so logs and dumps of hundreds
  of MB can be opened, scrolled, searched and saved. The status bar shows
  "Large file". Opening a file over 500 MB asks for confirmation.
- **Export and import settings** (File → Export Settings… / Import Settings…):
  preferences, snippets and macros in a JSON file, to move them to another Mac or
  back them up. A copy of the current settings is saved before importing.
  Trusted folders are never imported.
- **Convert to another encoding** (Encoding → Convert to): keeps the text and
  saves it in another encoding (e.g. Latin-1 → UTF-8); shows the line and column
  of any character that doesn't fit.
- **Fixes:** returning to a tab (or relaunching the app) with word wrap on now
  shows the same line instead of landing above or below it; the editor can no
  longer end up blank after closing every tab and opening another; clicking the
  git margin to restore a block responds on the right strip.

[Full release history](https://jcubillosz.github.io/gnote-plus-plus/changelog/)

## Support the project

GNote++ is free and built in spare time. If it saves you time, a
[donation via PayPal](https://www.paypal.com/ncp/payment/ARSKH5DQC8WAL)
helps keep it maintained and pays for the Apple developer account that lets it
open without security warnings.

---

## Español

GNote++ es un **editor de Markdown y código, gratuito, de código abierto para
macOS**, basado en el código fuente de [Notepad++](https://notepad-plus-plus.org/).
Pensado para escribir **prompts de IA, documentación y contenido web** con
vista previa en vivo y **diagramas Mermaid**, sobre el motor de edición y el
coloreado de sintaxis de Notepad++.

No es un port de la interfaz Win32 ni una capa de compatibilidad: la UI está
escrita de cero en SwiftUI y usa [Scintilla](https://www.scintilla.org/) como
componente de edición. Lo que se reutiliza de Notepad++ es su lógica de datos —
la detección de codificación (uchardet) y las definiciones de lenguajes y temas
(`langs.model.xml`, `stylers.model.xml`).

[Sitio web en español](https://jcubillosz.github.io/gnote-plus-plus/es/) ·
[Donar con PayPal](https://www.paypal.com/ncp/payment/ARSKH5DQC8WAL)

---

## Descargar

**[GNote++.dmg — v1.7.0](releases/v1.7.0/GNote++.dmg)** (también en
[Releases](https://github.com/jcubillosz/gnote-plus-plus/releases/tag/v1.7.0)).
Firmado con Developer ID y notarizado por Apple — se abre sin advertencias de
Gatekeeper.

### Novedades en 1.7.0

- **Archivos grandes:** los archivos de más de 50 MB (configurable en Ajustes →
  Editor) se abren como texto plano y sin las funciones pesadas — coloreado,
  ajuste de línea, minimapa, corrector, git, esquema, respaldo continuo — para
  que logs y volcados de cientos de MB se puedan abrir, recorrer, buscar y
  guardar. La barra de estado muestra "Archivo grande". Sobre 500 MB se pide
  confirmación antes de abrir.
- **Exportar e importar ajustes** (Archivo → Exportar ajustes… / Importar
  ajustes…): preferencias, fragmentos y macros en un archivo JSON, para llevarlos
  a otra Mac o respaldarlos. Antes de importar se guarda una copia de los
  ajustes actuales. Las carpetas de confianza nunca se importan.
- **Convertir a otra codificación** (Codificación → Convertir a): mantiene el
  texto y lo guarda en otra codificación (por ejemplo Latin-1 → UTF-8); avisa
  con línea y columna si algún carácter no cabe.
- **Correcciones:** al volver a una pestaña (o al relanzar la app) con ajuste de
  línea, la vista vuelve a la misma línea en vez de caer más arriba o más abajo;
  el editor ya no puede quedar sin dibujarse al cerrar todas las pestañas y abrir
  otra; el clic en el margen git para restaurar un bloque responde en la franja
  correcta.

[Historial completo de versiones](https://jcubillosz.github.io/gnote-plus-plus/es/changelog/)

## Qué hace

- **Editor Scintilla** con pestañas, árbol de archivos y temas claro y oscuro
  que siguen al sistema.
- **Coloreado de sintaxis** para todos los lenguajes de Notepad++, usando sus
  mismas definiciones y paletas, con negrita y cursiva.
- **Codificación y fin de línea**: se detectan al abrir y se conservan al
  guardar. Un archivo Latin-1 con CRLF se guarda como Latin-1 con CRLF.
- **Buscar y reemplazar** con expresiones regulares, coincidencia de
  mayúsculas, palabras completas, wrap-around y resaltado de todas las
  coincidencias.
- **Markdown**: coloreado en el editor y vista previa en vivo compatible con
  GitHub Flavored Markdown (tablas, listas de tareas, tachado, autolinks,
  alertas), renderizada con [cmark-gfm](https://github.com/github/cmark-gfm);
  **diagramas Mermaid** con exportación a PNG/SVG, esquema del documento e
  impresión/PDF.
- **Barra de formato compacta o grande**: la grande funciona como un
  procesador de texto, con íconos y nombre, desplegables con muestras
  (títulos, listas, alertas) y una cuadrícula para elegir el tamaño de la
  tabla.
- **Indentación automática** al escribir, **reindentar**, autocierre que pasa
  por encima del cierre, **formatear JSON y XML**, multicursor, marcadores,
  plegado, minimapa y buscar en archivos.
- Ir a la línea o a una posición, archivos recientes, restaurar la última
  pestaña cerrada, renombrar archivos.
- Interfaz en **español e inglés**, siguiendo el idioma del sistema.

## Requisitos

- macOS 13 o superior
- Xcode Command Line Tools (para compilar)

## Compilar

No hay proyecto de Xcode: es un paquete de Swift Package Manager.

```bash
cd mac/NppMacPOC
swift build
./scripts/make_app_bundle.sh
open .build/GNote++.app
```

`make_app_bundle.sh` arma el `.app` a mano a partir del binario de SwiftPM y lo
firma ad-hoc, que es lo que exige arm64 para poder ejecutarlo.

> El paquete alcanza `PowerEditor/`, `lexilla/` y `scintilla/` por symlinks
> relativos, así que hay que clonar el repositorio completo. Compilar solo la
> carpeta `mac/` no funciona.

## Créditos

GNote++ existe gracias al trabajo de otros:

| Componente | Autor | Licencia |
|---|---|---|
| [Notepad++](https://github.com/notepad-plus-plus/notepad-plus-plus) | Don Ho | GPL-3.0 |
| [Scintilla](https://www.scintilla.org/) · [Lexilla](https://www.scintilla.org/Lexilla.html) | Neil Hodgson | HPND |
| [uchardet](https://www.freedesktop.org/wiki/Software/uchardet/) | Mozilla · Free Software Foundation | MPL-1.1 |
| [pugixml](https://pugixml.org/) | Arseny Kapoulkine | MIT |
| [cmark-gfm](https://github.com/github/cmark-gfm) | John MacFarlane · GitHub | BSD-2 |
| [Boost.Regex](https://www.boost.org/doc/libs/release/libs/regex/) | John Maddock | BSL-1.0 |
| [Mermaid](https://mermaid.js.org/) | Knut Sveidqvist y colaboradores | MIT |

GNote++ no está afiliado a Notepad++ ni cuenta con su respaldo, y no usa su
nombre, su ícono ni su imagen de marca.

## Licencia

GPL-3.0, heredada de Notepad++. Ver [LICENSE](LICENSE).

Eso incluye tu derecho a obtener, estudiar, modificar y redistribuir este
código fuente.

## Apoyar el proyecto

Si GNote++ te resulta útil, puedes contribuir a su desarrollo:

**[Donar vía PayPal](https://www.paypal.com/ncp/payment/ARSKH5DQC8WAL)**
