#!/usr/bin/env bash
set -Eeuo pipefail

# Battle-only external asset downloader. Does not touch original Snake Battle code.
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
[[ -n "$ROOT" ]] || { echo "Run inside ~/Snake-battle-git"; exit 1; }
cd "$ROOT"
BRANCH="appgallery-ad-frequency-fix"
[[ "$(git branch --show-current)" == "$BRANCH" ]] || {
  echo "Wrong branch. Expected $BRANCH"; exit 1;
}
for x in curl unzip python3; do command -v "$x" >/dev/null || { echo "Missing $x"; exit 1; }; done

BASE="godot_battle/assets/external"
DRAGONS="$BASE/dragons"
SOUNDS="$BASE/audio/dragon"
mkdir -p "$DRAGONS" "$SOUNDS" "$BASE/vfx"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/snake-battle-assets"
mkdir -p "$CACHE"

fetch() {
  local url="$1" file="$2"
  [[ -s "$file" ]] && { echo "Already downloaded: $file"; return; }
  echo "Downloading $file (resume enabled; short timeout per attempt)"
  mkdir -p "$(dirname "$file")"
  touch "$file.part"
  local attempt=1
  while (( attempt <= 4 )); do
    echo "  Attempt $attempt/4"
    # HTTP/1.1 avoids the stalled HTTP/2 path seen on some networks.
    # Abort quickly if the server sends no data; keep .part for the next resume.
    if curl --http1.1 -fL --connect-timeout 15 --max-time 100 \
      --speed-time 20 --speed-limit 1024 \
      --retry 1 --retry-all-errors --retry-delay 3 --retry-max-time 35 \
      -C - "$url" -o "$file.part"; then
      if [[ -s "$file.part" ]] && unzip -tq "$file.part" >/dev/null 2>&1; then
        mv "$file.part" "$file"
        return 0
      fi
      echo "  Download ended but ZIP is incomplete; retaining partial data."
    else
      echo "  No usable transfer; preserving partial data for resume."
    fi
    attempt=$((attempt + 1))
    (( attempt <= 4 )) && sleep 3
  done
  echo "ERROR: Could not download a valid archive after 4 short attempts: $url"
  echo "Partial file preserved at: $file.part"
  return 1
}

echo "[1/4] Downloading 12 rigged dragon models (CC BY 4.0)"
fetch "https://models.vinish.dev/dragons/dragons-part-1.zip" "$CACHE/dragons-part-1.zip"
fetch "https://models.vinish.dev/dragons/dragons-part-2.zip" "$CACHE/dragons-part-2.zip"
unzip -oq "$CACHE/dragons-part-1.zip" -d "$DRAGONS"
unzip -oq "$CACHE/dragons-part-2.zip" -d "$DRAGONS"

echo "[2/4] Downloading publicly exposed CC0 dragon audio previews"
python3 - "$SOUNDS" <<'PY'
import html, pathlib, re, sys, urllib.request
out = pathlib.Path(sys.argv[1])
sources = [
 ("dragon_snarl_roar_cc0_preview", "https://freesound.org/people/Breviceps/sounds/466830/"),
 ("dragon_roar_cc0_preview", "https://freesound.org/people/JoelAudio/sounds/85568/"),
]
for name, page in sources:
    try:
        req = urllib.request.Request(page, headers={"User-Agent":"Mozilla/5.0"})
        page_data = urllib.request.urlopen(req, timeout=30).read().decode("utf-8", "replace")
        found = re.findall(r'<meta[^>]+(?:property|name)=["\']og:audio["\'][^>]+content=["\']([^"\']+)', page_data, re.I)
        found += re.findall(r'<source[^>]+src=["\']([^"\']+)', page_data, re.I)
        found += re.findall(r'https?://[^"\' ]+\.(?:mp3|wav|ogg|flac)(?:\?[^"\' ]*)?', page_data, re.I)
        urls = []
        for u in found:
            u = html.unescape(u).replace("\\/", "/")
            if u.startswith("//"): u = "https:" + u
            if u.startswith("https://") and u not in urls: urls.append(u)
        if not urls:
            print("Preview URL not exposed; source retained in license manifest:", page)
            continue
        suffix = pathlib.Path(urls[0].split("?")[0]).suffix or ".audio"
        target = out / (name + suffix)
        if target.exists() and target.stat().st_size:
            print("Already downloaded:", target.name); continue
        req = urllib.request.Request(urls[0], headers={"User-Agent":"Mozilla/5.0"})
        data = urllib.request.urlopen(req, timeout=60).read()
        if len(data) < 4096: raise RuntimeError("response is not an audio file")
        target.write_bytes(data)
        print("Saved", target.name, len(data), "bytes")
    except Exception as exc:
        print("Audio preview skipped:", name, exc)
PY

echo "[3/4] Recording verified VFX and music sources"
cat > "$BASE/vfx/FLAME_FX_SOURCE.txt" <<'EOF'
Flame FX - Godot 3D Effects by Binbun
https://binbun3d.itch.io/flame-fx
Free version: 964 kB. License: CC0 1.0.
Godot 4.x flame particle preset and overlay shader.
The ZIP is served after itch.io's free checkout ("No thanks, just take me to the downloads");
this script deliberately does not guess a private download URL.
EOF
cat > "$BASE/audio/MUSIC_SOURCE.txt" <<'EOF'
Chinese Game Music by BiteMe Games
https://bitemegames.itch.io/chinese-game-music
71 MB ZIP; contains "Dragon Dance" battle loop and "Lotus Pond" calm loop,
using guzheng, flute and drums. License: CC0 1.0.
Download is provided through itch.io's free checkout.
EOF
cat > "$BASE/ASSET_SOURCES_AND_LICENSES.md" <<'EOF'
# Battle external asset sources and licenses

## 12 rigged dragon models
Source: https://vinish.dev/free-3d-models/dragons
Direct archives: https://models.vinish.dev/dragons/dragons-part-1.zip
and https://models.vinish.dev/dragons/dragons-part-2.zip
GLB models with rigging and model-dependent Idle, Walk, Fly, Roar and Attack clips.
License: CC BY 4.0. Required credit:
"Dragon models by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0".
Mention modifications if recoloured or edited.

## Dragon sounds
Breviceps, "Dragon: Snarl, Roar + Attack" (CC0):
https://freesound.org/people/Breviceps/sounds/466830/
JoelAudio, "DRAGON_ROAR.wav" (CC0):
https://freesound.org/people/JoelAudio/sounds/85568/
Script downloads public preview media only if Freesound exposes a direct preview URL.
Preview files are labelled as previews; full-quality downloads may require the source site.

## Flame VFX
Binbun, "Flame FX - Godot 3D Effects" (CC0):
https://binbun3d.itch.io/flame-fx
Free Godot 4.x version is 964 kB and is retrieved through itch.io free checkout.

## Chinese battle music
BiteMe Games, "Chinese Game Music" (CC0):
https://bitemegames.itch.io/chinese-game-music
71 MB ZIP with a 60-second battle track "Dragon Dance" and a calm loop;
guzheng, flute and drums. Retrieved through itch.io free checkout.

## Scope
All assets belong under godot_battle/assets/external. The original Snake Battle
gameplay/assets are not modified by this downloader.
EOF

echo "[4/4] Validation"
find "$BASE" -type f -printf '%p %s bytes\n' | sort
echo "Download stage finished. Music and Flame FX ZIPs still require itch.io's free checkout."
echo "Uploading downloaded Battle assets to GitHub..."
if ! git diff --cached --quiet; then
  echo "ERROR: the Git index already contains staged changes. Commit or unstage them first; nothing will be uploaded."
  exit 1
fi
git add "$BASE"
if ! git diff --cached --quiet; then
  git commit -m "Add downloaded Battle dragon models and audio assets"
  git push origin "$BRANCH"
else
  echo "No new downloaded files to upload."
fi
echo "Upload step finished. Original Snake Battle files were not staged."
