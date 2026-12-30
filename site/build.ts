import { rm } from "node:fs/promises";
import { guides } from "./catalog";
import { guide, guidePath, home, missing, origin } from "./pages";

// Use the same public files for the static build and the local server.
const routes = new Map<string, () => string | Promise<string> | Blob>([["/", home]]);
const index = ["# C-Rex", "", "> Unofficial plugins for the Rex terminal and Claude Code.", "", "## Guides", ""];
for (const entry of guides) {
  const path = guidePath(entry.slug);
  routes.set(path, () => guide(entry));
  index.push(`- [${entry.name}](${origin}${path}) — ${entry.summary}`);
}

const urls = Array.from(routes.keys(), path => `  <url><loc>${origin}${path}</loc></url>`);
const sitemap = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls.join("\n")}
</urlset>\n`;

routes.set("/sitemap.xml", () => new Blob([sitemap], { type: "application/xml" }));
routes.set("/llms.txt", () => new Blob([index.join("\n") + "\n"], { type: "text/plain;charset=utf-8" }));
routes.set("/404.html", missing);
routes.set("/license.txt", () => Bun.file("LICENSE"));
for (const file of ["banner", "den", "pet", "builder", "oops"]) {
  routes.set(`/assets/${file}.png`, () => Bun.file(`assets/${file}.png`));
}
const assets = new Bun.Glob("{*.svg,*.webp,*.woff2,*-OFL.txt,robots.txt,_headers,site.css,site.js}");
for (const file of assets.scanSync({ cwd: "site/public" })) {
  routes.set(`/${file}`, () => Bun.file(`site/public/${file}`));
}

export async function build(output: "dist/site" | "dist/test-site") {
  const pages = new Map<string, string>();
  await rm(output, { force: true, recursive: true });
  for (const [path, render] of routes) {
    const body = await render();
    if (path.endsWith("/") && typeof body === "string") pages.set(path, body);
    await Bun.write(output + path + (path.endsWith("/") ? "index.html" : ""), body);
  }
  return pages;
}

if (import.meta.main) {
  if (Bun.argv.includes("--serve")) {
    const server = Bun.serve({
      hostname: "127.0.0.1",
      port: process.env.PORT || 3000,
      async fetch(req) {
        const url = new URL(req.url);
        const path = url.pathname.replace(/\/index\.html$/, "/");
        if (routes.has(path + "/")) return Response.redirect(path + "/" + url.search, 308);
        const render = routes.get(path);
        const body = await (render ?? missing)();
        return new Response(body, {
          status: render && render !== missing ? 200 : 404,
          headers: typeof body === "string" ? { "Content-Type": "text/html;charset=utf-8" } : undefined,
        });
      },
    });
    console.log(server.url.href);
  } else {
    const pages = await build("dist/site");
    console.log(`Built ${pages.size} pages in dist/site`);
  }
}
