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
- Interface in English and Spanish; automatic updates.

![GNote++ code editor on macOS with file tree, tabs, syntax highlighting and minimap](docs/screenshots/editor.png)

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

## What's new in 1.6.0

- **App language** selectable (System / Español / English) in Settings;
  applied on restart, with a **Restart now** button.
- **Settings by category**: General, Appearance, Font, Editor, View, Markdown
  and Git. The View menu is shorter: set-once options moved to Settings
  (View → View Settings…).
- **Themes**: System / Light / Dark mode plus a light and a dark theme of your
  choice among 20+ Notepad++ themes, with a color preview.
- **GNote++ icons** in the toolbar, sidebar, Markdown bar and Settings; the
  system icons are still available.
- **Security:** opening a folder with a git repository can no longer run
  programs defined in that repository's configuration (`core.fsmonitor`,
  filters, `textconv`).
- **Folder trust:** tools shipped by a project (formatters in `node_modules`,
  `.venv`, and the prettier configuration) ask for permission before running;
  without trust the system tool is used without that configuration. Trusted
  folders are managed in Settings → General.
- **Check for updates** (GNote++ → Check for Updates…, and automatic in
  Settings → General) using Sparkle.
- **The interface follows the theme colors** (tabs, sidebar, find and Markdown
  bars, status bar); it can be turned off in Settings → Appearance.
- **What's New**: after an update, a window shows what changed once; also in
  GNote++ → What's New in GNote++….
- **Fixes:** the Markdown preview kept the opposite theme when switching
  between light and dark; a freshly opened file could look blank by inheriting the previous
  tab's horizontal scroll; snippets with CRLF line endings inserted two line
  breaks; the tab bar could end up under the toolbar.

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

**[GNote++.dmg — v1.6.0](releases/v1.6.0/GNote++.dmg)** (también en
[Releases](https://github.com/jcubillosz/gnote-plus-plus/releases/tag/v1.6.0)).
Firmado con Developer ID y notarizado por Apple — se abre sin advertencias de
Gatekeeper.

### Novedades en 1.6.0

- **Idioma de la app** elegible (Sistema / Español / English) en Ajustes; se
  aplica al reiniciar, con botón **Reiniciar ahora**.
- **Ajustes por categorías**: General, Apariencia, Fuente, Editor, Vista,
  Markdown y Git. El menú Vista queda más corto: los ajustes "de una vez"
  pasaron a Ajustes (Vista → Ajustes de vista…).
- **Temas**: modo Sistema / Claro / Oscuro y un tema claro y otro oscuro a
  elección entre más de 20 temas de Notepad++, con muestra de colores.
- **Íconos propios** de GNote++ en la barra de herramientas, el panel lateral,
  la barra Markdown y Ajustes; se puede volver a los del sistema.
- **Seguridad:** abrir una carpeta con un repositorio git ya no puede ejecutar
  programas definidos en la configuración de ese repositorio (`core.fsmonitor`,
  filtros, `textconv`).
- **Confianza de carpeta:** las herramientas que trae un proyecto (formateadores
  en `node_modules`, `.venv`, y la configuración de prettier) piden permiso antes
  de ejecutarse; sin confianza se usa la herramienta del sistema sin esa
  configuración. Las carpetas de confianza se administran en Ajustes → General.
- **Buscar actualizaciones** (GNote++ → Buscar actualizaciones…, y automático en
  Ajustes → General) con Sparkle.
- **La interfaz toma los colores del tema** (pestañas, panel lateral, barras de
  búsqueda y Markdown, barra de estado); se puede desactivar en Ajustes →
  Apariencia.
- **Novedades**: después de actualizar, una ventana muestra una vez lo nuevo de
  la versión; también en GNote++ → Novedades de GNote++….
- **Correcciones:** la vista previa de Markdown quedaba con el tema opuesto al
  cambiar entre claro y oscuro; un archivo recién abierto podía verse en blanco por heredar
  el desplazamiento horizontal del anterior; los snippets con fin de línea CRLF
  insertaban dos saltos; la barra de pestañas podía quedar bajo la barra de
  herramientas.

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
