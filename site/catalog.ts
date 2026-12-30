// The guide itself lives next to the plugin. These are the short listings on the home page.
export const plugins = [
  {
    slug: "den", name: "The Den", host: "Rex", file: "docs/den.md", icon: "den.svg",
    summary: "Group your sessions, see live status and jump straight to the one that needs you.",
    title: "The Den – Group and switch Rex terminal sessions",
  },
  {
    slug: "control", name: "The Control Room", host: "Rex", file: "docs/control.md", icon: "control.svg",
    summary: "Lead a team of agents from one pane: the intent, what needs your answer and how each worker feels.",
    title: "The Control Room – Lead a team of coding agents in Rex",
  },
  {
    slug: "pet", name: "The Pet", host: "Rex", file: "docs/pet.md", icon: "pet.webp",
    summary: "A tiny dinosaur who watches your agents, eats tokens and lets you know when to jump in.",
    title: "The Pet – A Rex terminal pet for Claude Code and Codex",
  },
  {
    slug: "rex-images", name: "rex-images", host: "Claude Code", file: "plugins/rex-images/README.md", icon: "rex-images.svg",
    summary: "See the images you paste into Claude Code right in your Rex terminal.",
    title: "rex-images – Show pasted images in Claude Code on Rex",
  },
  {
    slug: "rex-lua", name: "rex-lua", host: "Claude Code", file: "plugins/rex-lua/README.md", icon: "rex-lua.svg",
    summary: "Teach Claude to write, test and debug Lua scripts and key bindings for Rex.",
    title: "rex-lua – A Claude Code skill for Rex Lua scripting",
  },
];

export const install = {
  slug: "", name: "Installation", file: "docs/install.md",
  title: "Install Rex plugins with Amber and Claude Code",
  summary: "Set up the Den, the Control Room and the Pet with Amber or a local clone. Add the C-Rex marketplace to Claude Code to install rex-images and rex-lua.",
};

export const guides = [install, ...plugins];
