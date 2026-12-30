import { guides, plugins, install } from "./catalog";
import mascot from "./mascot.svg" with { type: "text" };

export const origin = "https://c-rex.claxx.gg";
const author = "https://github.com/claylevering";
const repo = author + "/c-rex";
const rex = "https://www.superlogical.com/rex";
const amber = "https://github.com/rawnly/amber";
const preview = Bun.argv.includes("--preview");
const notice = preview ? '<p class="notice"><strong>The code is still private.</strong> You can read every guide here. The install commands are for the upcoming public release.</p>' : "";
const escape = Bun.escapeHTML;
const paths = {
  terminal: "m4 5 7 7-7 7m9 0h7",
  down: "M12 4v16m-7-7 7 7 7-7",
  right: "M4 12h16m-7-7 7 7-7 7",
  external: "M5 19 19 5M7 5h12v12",
  lock: "M7 10V7a5 5 0 0 1 10 0v3M5 10h14v11H5ZM12 15v2",
  pause: "M8 5v14m8-14v14",
  play: "m7 5 12 7-12 7Z",
  menu: "M3 6h18M3 12h18M3 18h18",
  book: "M12 6Q7 2 2 5v14q5-3 10 1 5-4 10-1V5q-5-3-10 1v14",
};
function icon(name: keyof typeof paths) {
  return `<svg class="icon ${name}" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><path d="${paths[name]}"/></svg>`;
}

const git = `<svg class="icon" aria-hidden="true" viewBox="0 0 24 24" fill="currentColor"><path d="M12 .7a11.6 11.6 0 0 0-3.68 22.61c.58.11.8-.25.8-.56v-2.14c-3.25.71-3.93-1.37-3.93-1.37-.53-1.36-1.29-1.72-1.29-1.72-1.05-.72.08-.7.08-.7 1.17.08 1.78 1.2 1.78 1.2 1.04 1.79 2.73 1.27 3.4.97.1-.76.41-1.27.74-1.56-2.59-.29-5.31-1.29-5.31-5.75 0-1.28.45-2.32 1.2-3.14-.12-.29-.52-1.48.11-3.09 0 0 .98-.31 3.2 1.2a11 11 0 0 1 5.82 0c2.22-1.51 3.2-1.2 3.2-1.2.63 1.61.23 2.8.11 3.09.75.82 1.2 1.86 1.2 3.14 0 4.47-2.72 5.45-5.32 5.74.42.37.79 1.08.79 2.18v3.15c0 .31.21.68.81.56A11.6 11.6 0 0 0 12 .7Z"/></svg>`;
const logo = `<a class="brand" href="/" aria-label="C-Rex home"><img src="/mark.svg" width="42" height="42" alt="">C-Rex</a>`;
const header = `<header class="wrap bar">
  ${logo}
  <nav aria-label="Main" id="main-menu">
    <a href="/#plugins">Plugins</a><a href="/docs/">Docs</a><a href="/#tools">Tools</a><a href="/#contribute">Contribute</a>
  </nav>
  <a class="button github" href="${preview ? "/#contribute" : repo}" ${preview ? 'aria-label="GitHub access" title="Private repository"' : ""}>${git}GitHub ${icon(preview ? "lock" : "external")}</a>
  <button type="button" id="toggle-menu" hidden aria-label="Menu" aria-controls="main-menu" aria-expanded="false">${icon("menu")}</button>
</header>`;

const footer = `<footer><div class="wrap">
  ${logo}
  <p>A fan project by <a href="${author}">Clay Levering</a>. Rex is made by Superlogical.<br>C-Rex is independent and unofficial.</p>
  <nav aria-label="Footer">
    <a href="/license.txt">MIT license</a>
    ${preview ? "" : `<a href="${repo}/security/policy">Security</a>`}
    <a href="${preview ? author : repo}">GitHub ${icon("external")}</a>
  </nav>
</div></footer>`;

const creature = `<button type="button" class="mascot" aria-label="Pet C-Rex" title="Pet C-Rex" disabled>${mascot}</button>`;
const pause = `<button type="button" hidden class="motion" aria-label="Pause animations">${icon("pause")}${icon("play")}</button>`;
const footprints = `<svg aria-hidden="true" class="prints" viewBox="0 0 64 43" fill="currentColor">
  <path d="M13 39C11 34 0 30 2 25Q4 22 12 27Q7 14 12 14Q15 13 19 24Q23 15 26 17C31 19 24 28 25 36Q24 41 13 39"/>
  <path d="M38 22C39 16 31 9 35 6Q38 4 43 12Q44 0 48 1Q52 1 50 13Q59 6 60 10C62 14 52 17 50 24Q47 28 38 22"/>
</svg>`;

export const guidePath = (slug: string) => slug ? `/docs/${slug}/` : "/docs/";
const card = (plugin: (typeof plugins)[number]) => `
  <a class="card" data-host="${plugin.host}" href="${guidePath(plugin.slug)}">
    <div class="card-top"><img width="92" height="84" alt="" src="/${plugin.icon}">${icon("right")}</div>
    <h3>${plugin.name}</h3>
    <p>${plugin.summary}</p>
    <span class="host">${plugin.host}</span>
  </a>`;

export function home() {
  const body = `<div class="island">
    ${header}
    <div class="sky" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div>
    <section class="wrap hero" id="content" aria-labelledby="name">
      <div class="intro">
        <h1 id="name">C-Rex<svg viewBox="0 0 65 62" aria-hidden="true"><path d="m8 27 7-20m11 31 21-21M37 55l20-6" fill="none" stroke="currentColor" stroke-width="11" stroke-linecap="round"/></svg></h1>
        <p>${preview ? "Playful" : "Open-source"} plugins for the <a href="${rex}">Rex terminal</a> and the coding agents that live in it.</p>
        <div class="actions">
          <a class="button primary" href="/docs/">${icon("terminal")} Get started</a>
          <a class="button" href="#plugins">Explore plugins ${icon("down")}</a>
        </div>
      </div>
      <div class="stage">${creature}</div>
    </section>
    ${pause}
  </div>
  <main class="wrap">
    <section id="plugins" aria-labelledby="directory">
      <div class="heading">
        <h2 id="directory">Plugins ${footprints}</h2>
        <div class="filters" hidden role="group" aria-label="Filter plugins">
          <button type="button" aria-pressed="true">All</button>
          <button type="button" aria-pressed="false">Rex</button>
          <button type="button" aria-pressed="false">Claude Code</button>
        </div>
      </div>
      <div class="cards">${plugins.map(card).join("")}</div>
      <p class="note">The Den, the Control Room and the Pet come in one Rex plugin. <a href="/docs/">${preview ? "See the setup guide" : "Install with Amber"} ${icon("right")}</a></p>
      ${notice}
    </section>
    <section id="tools" class="split">
      <div><h2>Tools we use</h2><p>Start with Rex. Pick up the other tools as you need them.</p></div>
      <dl>${[
        [rex, "Rex", "The terminal where C-Rex lives."],
        [amber, "Amber", "Install and update the Rex plugin."],
        ["https://code.claude.com/docs/en/plugins/overview", "Claude Code", "Run the image and Lua plugins in Rex."],
        ["https://github.com/qu8n/mddog", "mddog", "Read Markdown guides in a Rex pane."],
      ].map(([url, tool, summary]) => `<div><dt><a href="${url}">${tool} ${icon("external")}</a></dt><dd>${summary}</dd></div>`).join("")}</dl>
    </section>
    <section id="contribute" class="split">
      <img src="/assets/builder.png" alt="C-Rex wearing a hard hat and holding a wrench" loading="lazy" width="194" height="194">
      <div>${preview ? `<h2>C-Rex on GitHub</h2>
      <p>We’re getting the repository ready for contributions. Until it opens, GitHub shows a 404 unless you already have access.</p>
      <div class="actions"><a class="button primary" href="${author}">${git} Clay on GitHub</a>
      <a class="text-link" href="${repo}">Private repository ${icon("lock")}</a></div>` :
      `<h2>Help build C-Rex</h2>
      <p>Have a trick you use every day in Rex? Share an idea, improve a guide or build a plugin with us.</p>
      <div class="actions"><a class="button primary" href="${repo}/blob/main/CONTRIBUTING.md">${git} Contribute on GitHub</a>
      <a class="text-link" href="${repo}/issues/new/choose">Open an issue ${icon("external")}</a></div>`}</div>
    </section>
  </main>`;

  return page("/", "C-Rex – Plugins for the Rex terminal and Claude Code",
    "Group Rex sessions, track agents with a terminal pet, preview images and write Rex Lua with Claude Code. Install C-Rex with Amber or the Claude Code marketplace.",
    body, [
      { "@type": "WebSite", name: "C-Rex", url: origin + "/" },
      { "@type": "SoftwareSourceCode", name: "C-Rex", codeRepository: repo, url: origin + "/",
        license: origin + "/license.txt", programmingLanguage: ["Lua", "TypeScript"] },
      { "@type": "ItemList", name: "Rex and Claude Code plugins", itemListElement: plugins.map((p, i) => ({
        "@type": "ListItem", position: i + 1, name: p.name, url: origin + guidePath(p.slug),
      })) },
    ]);
}

export async function guide(entry: typeof install) {
  const path = guidePath(entry.slug);
  const markdown = await Bun.file(entry.file).text();
  const html = Bun.markdown.html(markdown, { noHtmlBlocks: true, noHtmlSpans: true, headings: { ids: true } });
  const content = new HTMLRewriter()
    .on("a", { element(el) {
      const href = el.getAttribute("href") ?? "";
      if (href === "../assets" && preview) el.removeAndKeepContent();
      else if (href === "../assets") el.setAttribute("href", repo + "/tree/main/assets");
      else if (!/^(https:\/\/|#|\/(?!\/))/.test(href)) throw new Error(`Review link in ${entry.file}: ${href}`);
    } })
    .on("img", { element(el) {
      const src = el.getAttribute("src");
      if (!src?.startsWith("../assets/")) throw new Error(`Review image in ${entry.file}: ${src}`);
      el.setAttribute("src", src.slice(2));
    } })
    .transform(html);

  const nav = guides.map(g => `<a href="${guidePath(g.slug)}"${g === entry ? ' aria-current="page"' : ""}>${g.name}</a>`).join("");
  const body = `${header}
    <main class="wrap docs" id="content">
      <aside>
        <h2>${icon("book")} Docs</h2>
        <nav aria-label="Documentation">${nav}</nav>
        <div class="mini">${creature}${pause}</div>
      </aside>
      <article class="${entry.slug || "install"}">
        <nav aria-label="Breadcrumb"><a href="/">C-Rex</a> / ${entry.slug ? '<a href="/docs/">Docs</a> / ' : ""}${entry.name}</nav>
        ${notice}
        ${content}
        <div class="endlinks">
          ${entry.slug ? `<a href="/docs/${entry.file.startsWith("plugins/") ? "#claude-code-plugins" : ""}">${icon("terminal")} Installation</a>` : `<a href="/#plugins">${icon("right")} Explore plugins</a>`}
          ${preview ? `<a href="/#contribute">${git} GitHub access</a>` : `<a href="${repo}/blob/main/${entry.file}">${git} View on GitHub</a>`}
        </div>
      </article>
    </main>`;
  const crumbs = [["C-Rex", "/"]];
  if (entry.slug) crumbs.push(["Docs", "/docs/"]);
  crumbs.push([entry.name, path]);
  return page(path, entry.title + " | C-Rex", entry.summary, body, [
    { "@type": "TechArticle", headline: entry.title, description: entry.summary, url: origin + path,
      author: { "@type": "Person", name: "Clay Levering", url: author }, isPartOf: { "@type": "WebSite", name: "C-Rex", url: origin + "/" } },
    { "@type": "BreadcrumbList", itemListElement: crumbs.map(([name, url], i) => ({
      "@type": "ListItem", position: i + 1, name, item: origin + url,
    })) },
  ]);
}

export function missing() {
  return page("/404.html", "Page not found | C-Rex", "Find the C-Rex plugins and installation guides.", `${header}
    <main class="wrap lost" id="content"><img src="/assets/oops.png" alt="C-Rex tangled in a cable" width="240" height="240">
      <h1>404 · Page not found</h1><a class="button primary" href="/">Back to C-Rex ${icon("right")}</a></main>`, []);
}

function page(path: string, title: string, description: string, body: string, graph: object[]) {
  const url = origin + path;
  const schema = JSON.stringify({ "@context": "https://schema.org", "@graph": graph }).replaceAll("<", "\\u003c");
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${escape(title)}</title>
  <meta name="description" content="${escape(description)}">
  <meta name="theme-color" content="#091833">
  <link rel="icon" href="/mark.svg" type="image/svg+xml">
  <link rel="preload" href="/fredoka.woff2" as="font" type="font/woff2" crossorigin>
  ${path === "/" ? '<link rel="preload" href="/island.webp" as="image" fetchpriority="high">' : ""}
  <link rel="stylesheet" href="/site.css">
  ${graph.length ? `<link rel="canonical" href="${url}">
  <meta property="og:type" content="${path === "/" ? "website" : "article"}">
  <meta property="og:site_name" content="C-Rex">
  <meta property="og:title" content="${escape(title)}">
  <meta property="og:description" content="${escape(description)}">
  <meta property="og:url" content="${url}">
  <meta property="og:image" content="${origin}/assets/banner.png">
  <meta property="og:image:width" content="1280"><meta property="og:image:height" content="640">
  <meta property="og:image:alt" content="C-Rex, a mint dinosaur pointing at a terminal">
  <meta name="twitter:card" content="summary_large_image">
  <script type="application/ld+json">${schema}</script>` : '<meta name="robots" content="noindex">'}
  <script src="/site.js" defer></script>
</head>
<body>
  <a class="skip" href="#content">Skip to content</a>
  ${body}
  ${footer}
</body>
</html>`;
}
