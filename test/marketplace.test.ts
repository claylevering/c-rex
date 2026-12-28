import { expect, test } from "bun:test";
import { readdir } from "node:fs/promises";
import { plugins } from "../.claude-plugin/marketplace.json";

// `claude plugin validate` accepts a listed plugin whose folder is missing.
test("the marketplace lists exactly the plugins in plugins/", async () => {
  const folders = await readdir(`${import.meta.dir}/../plugins`);
  expect(plugins.map((p) => p.source).sort()).toEqual(folders.map((name) => `./plugins/${name}`).sort());
});
