# C-Rex website

[The site](https://c-rex.claxx.gg/) is plain HTML, CSS and JavaScript built with Bun 1.4.2. No third-party runtime scripts, server functions or accounts are needed to work on it.

## Local changes

Run `bun run site` from the repository root. Refresh after saving a change. Use `PORT=4000 bun run site` if port 3000 is taken. Add `--preview` to see the notice for a private repository. Run `bun test ./test/site.test.ts` to check the catalog, links and search metadata.

- Edit the installation and Rex guides in [docs](../docs/). Each Claude Code guide comes from its plugin README.
- Add a listing in [catalog.ts](catalog.ts) and its artwork in [public](public/). Use a unique slug, title and description. The build generates the navigation, sitemap and `llms.txt`.
- For a Claude Code listing, render its SVG on a transparent 512 × 512 canvas as `.claude-plugin/icon.png` inside the plugin. Point its manifest homepage at the published guide.
- [pages.ts](pages.ts) renders the HTML. [mascot.svg](mascot.svg) has separate moving parts. [site.css](public/site.css) animates them and [site.js](public/site.js) handles interaction and motion preferences.
- Only place public material in `site/public`. Review images and example data before publishing. The build also copies selected artwork from [assets](../assets/).

## Publish

Use a trusted checkout. The commands below run the [Cloudflare CLI](https://developers.cloudflare.com/cf/get-started/) at a fixed version. Sign in on the maintainer's machine with `bunx cf@1.4.0 auth login`. GitHub Actions has no Cloudflare access.

While GitHub is private, use `bun run build --preview`. This keeps the website public and indexable and marks the GitHub links as restricted. Once the repository, install tags and guides are public, omit `--preview`.

```sh
bun run build --preview
bunx cf@1.4.0 deploy dist/site --dry-run
```

Check the files in `dist/site` and the target in [cloudflare.config.ts](../cloudflare.config.ts). Run `bunx cf@1.4.0 deploy --prebuilt` to publish the prepared output. For a fork, change the Worker name, domain, repository links, canonical origin and robots sitemap before deploying.

Cloudflare serves the static Worker on `c-rex.claxx.gg`. Two zone rules live outside the Worker configuration.

- A proxied `AAAA` record for `crex` points to `100::`. The `crex_to_c_rex` Single Redirect sends that hostname to HTTPS on `c-rex.claxx.gg` with status 301, preserving path and query.
- `crex_public_docs` skips Super Bot Fight Mode only for GET and HEAD on `c-rex.claxx.gg` so crawlers can read the public files. Other WAF checks still apply. Revisit this exception before adding dynamic endpoints.

Check the homepage, one guide, a missing URL and the alias after publishing.

```sh
curl -I https://c-rex.claxx.gg/
curl -I https://c-rex.claxx.gg/docs/den/
curl -I https://c-rex.claxx.gg/not-a-page
curl -I 'https://crex.claxx.gg/docs/pet/?from=alias'
```

## Search

Verify the HTTPS property in [Google Search Console](https://search.google.com/search-console) and [Bing Webmaster Tools](https://www.bing.com/webmasters/). Submit [sitemap.xml](https://c-rex.claxx.gg/sitemap.xml) in both. Check the indexed canonical and any fetch errors for the homepage and guides. [DuckDuckGo](https://duckduckgo.com/duckduckgo-help-pages/results/sources) uses Bing for many of its traditional results. The [robots file](https://c-rex.claxx.gg/robots.txt) allows search and points at the sitemap.

## Art and fonts

C-Rex follows the [art brief](../assets/BRIEF.md). The local Latin variable fonts are [Fredoka](https://fontsource.org/fonts/fredoka) and [Nunito Sans](https://fontsource.org/fonts/nunito-sans). Their [Fredoka](public/fredoka-OFL.txt) and [Nunito Sans](public/nunito-sans-OFL.txt) OFL licenses ship with the site.

<details>
<summary>Island illustration prompt</summary>

The background in [public/island.webp](public/island.webp) was generated with the built-in ImageGen tool in generation mode and encoded as WebP. The animated character is drawn separately in SVG.

> Panoramic 3:1 wide, full bleed 2D illustration, production BACKGROUND LAYER ONLY for an original cute dinosaur-themed developer website. A lush prehistoric island at twilight under an expansive deep midnight blue sky with a few little pinpricks of stars. Beautiful polished 2D vector animation art direction, graphic layered silhouettes with curvy simplified shapes and soft gradient shading, no outline or grain, cozy, mysterious, joyful. Dark inky navy #0d1934 at the top and across the left two thirds, coming to luminous muted cornflower and deep teal atmospheric haze near the low horizon on the right. In the far distance, one very distinct small blue gently conical volcano on the far right (center x 89%, summit y 49%) with a bit of orange-coral lava trickling over its lip, a small delicate curling blue plume and a few drifting embers. Several layered soft tabletop mountains in indigo twilight disappearing into teal mist, a sliver of lagoon, silhouettes of slender prehistoric palms. A very low undulating band of near-black blue jungle foliage silhouettes grounds the bottom edge, framing the lower corners with lush fern fronds and broad tropical leaves with a few mint-tipped fern highlights. The bottom edge blends into flat dark midnight #0b152b. Keep foreground low and dark, trees only at the extreme edges. The whole middle and left must stay EMPTY deep navy sky for an overlay, no subject at all. Keep middle-right area between 52%-80% x empty too for the character we will composite later. Some tiny firefly points down at the bottom. Large quiet shapes, purposeful, restrained, no texture, soft luminous atmosphere. Very wide landscape format. NO typography, no text, no logos, no UI, no border, no moon, no characters, no animals, no dinosaurs.

</details>
