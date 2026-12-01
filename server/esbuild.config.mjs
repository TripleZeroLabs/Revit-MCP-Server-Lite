import { build } from "esbuild";
import { readFileSync } from "fs";

const { version } = JSON.parse(readFileSync(new URL("./package.json", import.meta.url), "utf-8"));

// Bundle everything into one self-contained file so the installed server needs
// only node.exe + index.mjs (no node_modules, no package.json).
await build({
  entryPoints: ["src/index.ts"],
  bundle: true,
  platform: "node",
  target: "node18",
  format: "esm",
  outfile: "build/index.mjs",
  define: { __SERVER_VERSION__: JSON.stringify(version) },
  banner: {
    // Bundled CommonJS dependencies expect require() to exist.
    js: 'import { createRequire as __createRequire } from "module";\nconst require = __createRequire(import.meta.url);',
  },
  sourcemap: false,
  minify: false,
});

console.log(`Build complete: build/index.mjs (v${version})`);
