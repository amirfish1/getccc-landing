#!/usr/bin/env bash
# Publish the CCC docs site into this repo so https://getccc.dev keeps its
# own name. The source site stays on https://ccc.amirfish.ai because shipped
# Mac apps read the Sparkle appcast from that host.
set -euo pipefail

SRC="${1:-}"
DEST="${2:-}"
if [[ -z "$SRC" || -z "$DEST" ]]; then
  echo "usage: sync-from-ccc.sh <ccc-repo-or-docs-dir> <dest>" >&2
  exit 2
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

if [[ -e "$SRC/.git" ]]; then
  git -C "$SRC" archive HEAD docs | tar -x -C "$STAGE"
  DOCS="$STAGE/docs"
elif [[ -f "$SRC/index.html" ]]; then
  mkdir -p "$STAGE/docs"
  cp -a "$SRC"/. "$STAGE/docs"/
  DOCS="$STAGE/docs"
else
  echo "source is neither a CCC checkout nor a docs directory: $SRC" >&2
  exit 2
fi

rm -f "$DOCS/CNAME"

python3 - "$DOCS" << 'PY'
import os, sys
root = sys.argv[1]
exts = {".html", ".js", ".css", ".xml", ".json", ".md", ".svg", ".txt", ".yml", ".yaml", ".webmanifest", ".map", ".py"}
for dirpath, _, names in os.walk(root):
    for name in names:
        path = os.path.join(dirpath, name)
        if os.path.splitext(name)[1].lower() not in exts:
            continue
        try:
            text = open(path, encoding="utf-8").read()
        except UnicodeDecodeError:
            continue
        updated = (
            text.replace("https://ccc.amirfish.ai", "https://getccc.dev")
                .replace("http://ccc.amirfish.ai", "https://getccc.dev")
                .replace("ccc.amirfish.ai", "getccc.dev")
        )
        if updated != text:
            with open(path, "w", encoding="utf-8", newline="") as fh:
                fh.write(updated)
PY

python3 - "$DOCS" << 'PY'
import os, re, sys
root = sys.argv[1]
# getccc.dev is an outreach mirror, not a second canonical site. The blanket
# host rewrite above intentionally keeps user-facing links on getccc.dev, but
# canonicals must still consolidate ranking on ccc.amirfish.ai and the mirror
# must be noindex,follow so Google can crawl through without indexing duplicates.
for dirpath, _, names in os.walk(root):
    for name in names:
        if not name.endswith(".html"):
            continue
        path = os.path.join(dirpath, name)
        text = open(path, encoding="utf-8").read()
        updated = re.sub(
            r'(<link\s+rel=["\']canonical["\']\s+href=["\'])https://getccc\.dev',
            r'\1https://ccc.amirfish.ai',
            text,
            flags=re.I,
        )
        if not re.search(r'<meta\s+name=["\']robots["\']', updated, re.I):
            robots = '<meta name="robots" content="noindex,follow">'
            if re.search(r'<link\s+rel=["\']canonical["\'][^>]*>', updated, re.I):
                updated = re.sub(
                    r'(<link\s+rel=["\']canonical["\'][^>]*>)',
                    r'\1\n' + robots,
                    updated,
                    count=1,
                    flags=re.I,
                )
            elif "<head>" in updated:
                updated = updated.replace("<head>", "<head>\n" + robots, 1)
            else:
                updated = re.sub(
                    r'(<meta\s+name=["\']viewport["\'][^>]*>)',
                    r'\1\n' + robots,
                    updated,
                    count=1,
                    flags=re.I,
                )
        if updated != text:
            with open(path, "w", encoding="utf-8", newline="") as fh:
                fh.write(updated)
PY

python3 - "$DOCS/index.html" << 'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
marker = "<!-- getccc-outreach-utm -->"
snippet = """<!-- getccc-outreach-utm -->
<script>
(function () {
  try {
    var url = new URL(location.href);
    var q = url.searchParams;
    var missing = ["utm_source", "utm_medium", "utm_campaign"].every(function (key) {
      return !q.has(key);
    });
    if (q.has("utm_content") && missing) {
      q.set("utm_source", "email");
      q.set("utm_medium", "outreach");
      q.set("utm_campaign", "gh-leadgen");
      history.replaceState(null, "", url.pathname + url.search + url.hash);
    }
  } catch (e) {}
})();
</script>
"""
if marker not in text:
    needle = '<script src="/analytics.js" defer></script>'
    if needle in text:
        text = text.replace(needle, snippet + needle, 1)
    else:
        text = text.replace("<head>", "<head>\n" + snippet, 1)
    path.write_text(text, encoding="utf-8")
PY

mkdir -p "$DEST"
rsync -a --delete \
  --exclude '.git/' \
  --exclude '.github/' \
  --exclude '/scripts/' \
  --exclude '/README.md' \
  --exclude '/CNAME' \
  "$DOCS"/ "$DEST"/

printf '%s\n' 'getccc.dev' > "$DEST/CNAME"

if grep -R -n -I --exclude-dir=.git --exclude-dir=.github --exclude-dir=scripts --exclude=README.md "ccc.amirfish.ai" "$DEST" 2>/dev/null | grep -v 'rel="canonical"' >/tmp/getccc-host-leftovers.txt; then
  echo "host rewrite left non-canonical ccc.amirfish.ai in the published copy:" >&2
  cat /tmp/getccc-host-leftovers.txt >&2
  exit 1
fi

test -f "$DEST/index.html"
test -f "$DEST/.nojekyll"
grep -q 'https://getccc.dev' "$DEST/index.html"
grep -q 'getccc-outreach-utm' "$DEST/index.html"
echo "synced site into $DEST"
