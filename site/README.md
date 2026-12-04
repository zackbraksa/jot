# Jot landing page

A responsive, dependency-free page for Jot. The download links point to the signed
and notarized Jot 1.0.1 universal build on GitHub Releases. macOS 14 or later is
required.

Cloudflare Pages project `jot` serves https://jot.braksa.xyz/.
Keep `updates/appcast.xml` in the Pages deployment for Sparkle.

Preview from this directory.

```fish
python3 -m http.server 4180 --bind 127.0.0.1
```

Open http://127.0.0.1:4180. The page needs no build step. Its fonts and assets are
local, and it has no analytics or forms. The preview shows the real editor with
sample text and staged menu bar framing. The icon is copied from Jot’s app assets.
