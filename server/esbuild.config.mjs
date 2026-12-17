import { build } from "esbuild";
import { copyFileSync, readFileSync } from "fs";

const { version } = JSON.parse(readFileSync(new URL("./package.json", import.meta.url), "utf-8"));

// Bundle everything into one self-contained file so the installed server needs
// only node.exe + index.mjs + sql-wasm.wasm (no node_modules, no package.json).
await build({
  entryPoints: ["src/index.ts"],
  bundle: true,
  platform: "node",
  target: "node18",
  format: "esm",
  outfile: "build/index.mjs",
  define: { __SERVER_VERSION__: JSON.stringify(version) },
  banner: {
    // Bundled CommonJS dependencies expect require(), __filename and __dirname
    // to exist (sql.js uses __dirname to find its WASM file).
    js: [
      'import { createRequire as __createRequire } from "module";',
      'import { fileURLToPath as __fileURLToPath } from "url";',
      'import { dirname as __dirnameOf } from "path";',
      "const require = __createRequire(import.meta.url);",
      "const __filename = __fileURLToPath(import.meta.url);",
      "const __dirname = __dirnameOf(__filename);",
    ].join("\n"),
  },
  sourcemap: false,
  minify: false,
});

// sql.js loads its WASM binary from next to the bundle at runtime.
copyFileSync(
  new URL("./node_modules/sql.js/dist/sql-wasm.wasm", import.meta.url),
  new URL("./build/sql-wasm.wasm", import.meta.url)
);

console.log(`Build complete: build/index.mjs + build/sql-wasm.wasm (v${version})`);
