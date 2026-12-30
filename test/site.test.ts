import { expect, test } from "bun:test";
import { plugins as marketplace } from "../.claude-plugin/marketplace.json";
import { build } from "../site/build";
import { plugins } from "../site/catalog";
import { origin } from "../site/pages";

test("every marketplace plugin and Rex action has a guide", async () => {
  const init = await Bun.file("rex/lua/crex/init.lua").text();
  const actions = [...init.matchAll(/name\s*=\s*"crex_(\w+)"/g)].map(m => m[1]!);
  expect(plugins.map(p => p.slug).sort()).toEqual([...actions, ...marketplace.map(p => p.name)].sort());
});

test("static pages link to real files, have unique metadata and match the sitemap", async () => {
  const output = "dist/test-site";
  const pages = await build(output);
  const sitemap = await Bun.file(output + "/sitemap.xml").text();
  expect([...sitemap.matchAll(/<loc>(.*?)<\/loc>/g)].map(m => m[1])).toEqual(
    [...pages.keys()].map(path => origin + path),
  );
  expect(await Bun.file(output + "/robots.txt").text()).toContain(`Sitemap: ${origin}/sitemap.xml`);
  expect(await Bun.file(output + "/404.html").text()).toContain('content="noindex"');
  const titles = new Set<string>();
  const descriptions = new Set<string>();
  for (const [path, html] of pages) {
    expect(pages.get("/")!).toContain(`href="${path}"`);
    expect(html).toContain(`rel="canonical" href="${origin}${path}"`);
    expect(html).not.toContain("noindex");
    expect(html.match(/<h1\b/g)).toHaveLength(1);
    titles.add(html.match(/<title>(.+)<\/title>/)![1]!);
    descriptions.add(html.match(/<meta name="description" content="(.+?)"/)![1]!);
    const schema = JSON.parse(html.match(/<script type="application\/ld\+json">(.+?)<\/script>/)![1]!);
    expect(schema["@graph"][0].url).toBe(origin + path);
    for (const [, link] of html.matchAll(/(?:href|src)="([^"]+)"/g)) {
      const { origin: host, pathname, hash } = new URL(link!, origin + path);
      if (host !== origin) continue;
      if (hash) expect(pages.get(pathname)).toContain(`id="${hash.slice(1)}"`);
      const file = output + pathname + (pathname.endsWith("/") ? "index.html" : "");
      expect(await Bun.file(file).exists(), `${path} links to ${link}`).toBe(true);
    }
  }
  expect(titles.size).toBe(pages.size);
  expect(descriptions.size).toBe(pages.size);
});
