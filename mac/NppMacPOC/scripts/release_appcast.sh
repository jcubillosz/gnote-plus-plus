#!/bin/bash
# Agrega la versión recién notarizada al appcast de Sparkle
# (scripts/public_site/appcast.xml, que export_public_repo.sh publica en el sitio).
#
# Uso (después de release_notarize.sh, antes del export):
#   ./scripts/release_appcast.sh .build/release/GNote++.dmg 1.6.0
#
# Firma el DMG con sign_update de Sparkle, que toma la clave privada EdDSA del
# Llavero (la que creó generate_keys; ver scripts/RELEASE.md). El DMG que se sube
# al release de GitHub tiene que ser exactamente este: la firma cubre sus bytes.
#
# Variables para pruebas o rutas no estándar: SPARKLE_SIGN_UPDATE, APPCAST,
# CHANGELOG_DIR, INFO_PLIST, PUBLIC_REPO.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$ROOT/../.." && pwd)"

DMG="${1:?Uso: $0 <archivo.dmg> <versión X.Y.Z>}"
VERSION="${2:?Uso: $0 <archivo.dmg> <versión X.Y.Z>}"
APPCAST="${APPCAST:-$REPO_ROOT/scripts/public_site/appcast.xml}"
CHANGELOG_DIR="${CHANGELOG_DIR:-$REPO_ROOT/scripts/changelog}"
INFO_PLIST="${INFO_PLIST:-$ROOT/AppResources/Info.plist}"
PUBLIC_REPO="${PUBLIC_REPO:-jcubillosz/gnote-plus-plus}"
SIGN_UPDATE="${SPARKLE_SIGN_UPDATE:-$ROOT/.build/artifacts/sparkle/Sparkle/bin/sign_update}"

fail() { echo "error: $*" >&2; exit 1; }

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "la versión debe ser X.Y.Z (sin la v): $VERSION"
[ -f "$DMG" ] || fail "no existe el DMG: $DMG"
[ -f "$APPCAST" ] || fail "no existe el appcast: $APPCAST"
[ -x "$SIGN_UPDATE" ] || fail "no se encuentra sign_update en $SIGN_UPDATE (correr swift build primero para bajar Sparkle)"

# Sparkle compara sparkle:version con el CFBundleVersion instalado: si el appcast
# dijera otra cosa que el Info.plist con que se armó el DMG, ofrecería la misma
# versión para siempre o nunca la ofrecería.
SHORT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INFO_PLIST")"
BUNDLE_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$INFO_PLIST")"
[ "$SHORT_VERSION" = "$VERSION" ] || fail "Info.plist dice $SHORT_VERSION, no $VERSION"

SIGN_OUTPUT="$("$SIGN_UPDATE" "$DMG")" || fail "sign_update falló (¿está la clave en el Llavero?)"

DMG_SIZE="$(stat -f%z "$DMG")"

python3 -I - "$APPCAST" "$DMG" "$DMG_SIZE" "$VERSION" "$BUNDLE_VERSION" "$CHANGELOG_DIR" "$PUBLIC_REPO" "$SIGN_OUTPUT" <<'PY'
import email.utils
import os
import re
import sys
import tempfile
import urllib.parse
import xml.etree.ElementTree as ET

appcast, dmg, size, version, bundle_version, changelog_dir, repo, sign_output = sys.argv[1:]

def fail(msg):
    sys.exit(f"error: {msg}")

m = re.search(r'sparkle:edSignature="([A-Za-z0-9+/=]+)"', sign_output)
if not m:
    fail(f"salida inesperada de sign_update: {sign_output!r}")
signature = m.group(1)
m = re.search(r'length="(\d+)"', sign_output)
if m and m.group(1) != size:
    fail(f"sign_update midió {m.group(1)} bytes y el DMG tiene {size}")

heading = re.compile(r"^## (\S+) — (\d{4}-\d{2}-\d{2})\s*$")

def notes(lang):
    path = os.path.join(changelog_dir, f"{lang}.md")
    lines, inside = [], False
    with open(path, encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\n")
            if line.startswith("## "):
                if inside:
                    break
                h = heading.match(line)
                inside = bool(h and h.group(1) == version)
            elif inside:
                lines.append(line)
    text = "\n".join(lines).strip()
    if not text:
        fail(f'falta "## {version} — AAAA-MM-DD" (con fecha) en {path}')
    # CDATA no admite "]]>" adentro: se parte en dos secciones.
    return text.replace("]]>", "]]]]><![CDATA[>")

with open(appcast, encoding="utf-8") as f:
    source = f.read()

for item in ET.fromstring(source).iter("item"):
    existing = item.findtext("{http://www.andymatuschak.org/xml-namespaces/sparkle}version")
    if existing == bundle_version:
        fail(f"el appcast ya tiene un item con sparkle:version {bundle_version}")

# Nombre del asset tal como lo sube gh release create (el del archivo); "+" va escapado.
asset = urllib.parse.quote(os.path.basename(dmg))
url = f"https://github.com/{repo}/releases/download/v{version}/{asset}"

item = f"""    <item>
      <title>GNote++ {version}</title>
      <pubDate>{email.utils.formatdate(usegmt=True)}</pubDate>
      <sparkle:version>{bundle_version}</sparkle:version>
      <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>13.0</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>https://jcubillosz.github.io/gnote-plus-plus/changelog/</sparkle:fullReleaseNotesLink>
      <description sparkle:format="markdown"><![CDATA[{notes("en")}]]></description>
      <description xml:lang="es" sparkle:format="markdown"><![CDATA[{notes("es")}]]></description>
      <enclosure url="{url}" length="{size}" type="application/octet-stream" sparkle:edSignature="{signature}"/>
    </item>
"""

# Texto, no ElementTree: reescribir con ET cambiaría prefijos y perdería los CDATA.
# El más nuevo va primero (lo que Sparkle lee arriba es lo que se ve en el feed).
first = re.search(r"^[ \t]*<item>", source, re.M)
if first:
    at = first.start()
else:
    close = source.find("</channel>")
    if close < 0:
        fail("el appcast no tiene </channel>")
    at = source.rfind("\n", 0, close) + 1
result = source[:at] + item + source[at:]
ET.fromstring(result)

fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(appcast)))
with os.fdopen(fd, "w", encoding="utf-8") as f:
    f.write(result)
# mkstemp crea con 0600: sin esto el appcast perdería sus permisos al reemplazarlo.
os.chmod(tmp, os.stat(appcast).st_mode & 0o777)
os.replace(tmp, appcast)
print(f"==> Agregada la {version} a {appcast}")
print(f"    {url}")
PY

echo "    Revisar con git diff, commitear y seguir con export_public_repo.sh (scripts/RELEASE.md)."
