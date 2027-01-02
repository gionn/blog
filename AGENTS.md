# Blog

## Commands

```bash
bundle exec jekyll serve    # local dev server at http://localhost:4000
bundle exec jekyll build    # build static output to _site/
```

Pre-commit hooks run automatically on commit and optimize images via `jpegoptim` and `optipng`. If they modify an image, re-stage it and commit again.

### Bumping Ruby and Node.js

- `.ruby-version` and `.node-version`: read by mise locally and by Cloudflare Pages. Use the exact default versions of the [Pages build image](https://developers.cloudflare.com/pages/configuration/build-image/), patch included: other versions have to be installed on every deploy, which makes it slow.
- `Dockerfile`: the `timbru31/ruby-node` tag and its `sha256` digest, used by the `docker-test` workflow. The tag is `<Ruby major.minor>-<Node.js major>` and must match the two files above. Do not drop the Node.js part: the plain `3.4` tag is no longer rebuilt. Dependabot only refreshes the digest: new Ruby minors and majors are ignored in `.github/dependabot.yml`, so bump those by hand.

Then run `bundle install` and `bundle exec jekyll build`.

## Architecture

Static Jekyll blog using the [Hydeout](https://github.com/fongandrew/hydeout) theme. Minimal customization — one layout override (`_layouts/post.html`, which also appends a muted "View source on GitHub" link after the tags) and four includes (`_includes/`).

`robots.txt`, `llms.txt`, and `404.html` are custom root-level files (not theme/plugin defaults): `robots.txt` explicitly allows known AI crawlers (GPTBot, ClaudeBot, etc.); `llms.txt` is a generated index of all posts per the [llms.txt](https://llmstxt.org) convention; `404.html` avoids Cloudflare Pages' default soft-404 (SPA-style homepage fallback) for unmatched paths. In production `jekyll-minifier` runs every output file through the HTML compressor, so `llms.txt` and `robots.txt` are listed under its `exclude` in `_config.yml`; without that they collapse onto a single line and stop parsing. `jekyll-last-modified-at` is enabled so JSON-LD `dateModified` reflects real git history.

`_plugins/markdown_pages.rb` writes a Markdown copy next to every generated HTML page, unless its front matter has `markdown: false` as `404.html` does (`/cv/` gets `/cv/index.md`, `/foo.html` gets `/foo.md`), so agents can read the site as Markdown. It sets `page.markdown_url`, which `_includes/custom-head.html` uses to link to the copy with `rel="alternate"`, `llms.txt` lists the copies instead of the HTML pages (the build fails if a listed page has none), and `_headers` (Cloudflare Pages) sets its content type and a canonical link back to the HTML page. There is deliberately no `Accept: text/markdown` negotiation, which would need a Cloudflare rule: agents request the `.md` URL directly. HTML comments are stripped from the Markdown, as the minifier does for the HTML. Posts end with a short note about the author, how to get in touch and how to support the blog, in Italian for `italiano` posts; the about page has the last two in place of the HTML donations box. The texts are in `_config.yml` under `markdown_notes` (any missing one is skipped), and `llms.txt` reuses the contact one. The support links must match `_includes/donations.html`.

The heart in the sidebar icon row (`_includes/custom-icon-links.html`, after the RSS and tags icons) toggles a MySpace-era palette as an easter egg: `assets/css/_myspace.scss` holds the themed rules under `html[data-theme="myspace"]`, `assets/js/myspace.js` toggles the attribute and injects the marquee, `assets/js/myspace-song.js` synthesizes the chiptune loop with Web Audio, and the inline snippet in `_includes/custom-head.html` restores the saved choice before first paint. The preference lives in `localStorage` under `gionn:myspace`; keep that key in sync across the files. Sound is on by default once the egg is enabled and the ♪ button stores the choice under `gionn:myspace-sound`. A restored page tries to resume the tune immediately, falling back to the first click or keypress because browsers block audio without a gesture.

**Post frontmatter fields:**
- `layout: post` — always
- `title` — quoted if it contains special characters
- `permalink: /YYYY/slug/` — always set explicitly
- `image: /images/YYYY/filename.png` — optional hero image
- `excerpt` — optional HTML preview snippet
- `tags` — lowercase, hyphenated (e.g. `nextjs`, `open-source`)
- `hidden: true` — hides post from index listing

## Content conventions

- Blog is bilingual (English and Italian). Italian posts use the `italiano` tag; English posts have no language tag.
- No em-dashes (`—`). Use colons, commas, or parentheses instead.
- Use bold (`<strong>`) on 2-3 words at most, and use it freely every 2-3 lines to help readers skim.
- Images go in `images/YYYY/` and are auto-optimized by pre-commit hooks.
- Permalinks: prefer year-only for new posts (`/2026/slug/`), but many legacy posts use the default `/:year/:month/:day/:title/` pattern unless they set `permalink:` explicitly.

## Hero images

When drafting a new post, propose a hero in the house style without being asked: describe the idea in a line or two, then draw it. Skip it when a real photo or screenshot tells the story better.

Heroes are hand-written SVGs kept in `_heroes/<post-slug>.svg` (Jekyll ignores the folder) and rendered to PNG in `images/YYYY/`. Start from an existing source such as `_heroes/portfolio-update-2026.svg`. `images/2026/running-stack-hero.png` and `images/2026/vibe-audit-hero.png` are the other references for the look.

- Canvas 1408x768. Flat shapes, rounded corners, one soft tan drop shadow under the main objects. No gradients, outlines around objects, or photorealism.
- Background `#FCF6E9` with three large circles bleeding off the edges (`#F2E5C8`, `#F4E6CC`), plus two or three four-point stars and a few small dots.
- Palette: navy `#3D405B`, dark `#2B2D42`, coral `#E07A5F`, sage `#81B29A`, yellow `#F2B84B`, tan `#C9A066`, sand `#D9CDB4`, paper `#FFFEF9`. Sage means good, coral means bad or is the accent.
- Two to four everyday objects that tell the point of the post (clipboard, app window, phone, receipt), optionally joined by a looping coral thread.
- Text in DejaVu Sans, short, in the language of the post. Titles bold with a short coral underline. End a checklist with a punchline.
- Any number shown must match the post. Never show euro amounts from the portfolio.

Render, then look at the PNG before using it (overlaps, clipped text):

```bash
google-chrome --headless=new --hide-scrollbars --force-device-scale-factor=1 \
  --window-size=1408,768 --screenshot=images/YYYY/<post-slug>-hero.png \
  "file://$PWD/_heroes/<post-slug>.svg"
```
