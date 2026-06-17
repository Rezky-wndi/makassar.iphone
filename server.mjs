import { createReadStream, existsSync, statSync } from "node:fs";
import { extname, join, normalize, resolve } from "node:path";
import { createServer } from "node:http";

const root = resolve(process.cwd());
const port = Number(process.env.PORT || 4173);

const types = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".webmanifest": "application/manifest+json; charset=utf-8",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".svg": "image/svg+xml",
};

function fileFor(url) {
  const cleanUrl = decodeURIComponent(url.split("?")[0]);
  const safePath = normalize(cleanUrl).replace(/^(\.\.[/\\])+/, "");
  const target = resolve(join(root, safePath === "/" ? "index.html" : safePath));
  if (!target.startsWith(root)) return null;
  if (existsSync(target) && statSync(target).isFile()) return target;
  return resolve(join(root, "index.html"));
}

createServer((req, res) => {
  const target = fileFor(req.url || "/");
  if (!target) {
    res.writeHead(403);
    res.end("Forbidden");
    return;
  }

  const contentType = types[extname(target)] || "application/octet-stream";
  res.writeHead(200, {
    "Content-Type": contentType,
    "Cache-Control": "no-store",
  });
  createReadStream(target).pipe(res);
}).listen(port, "0.0.0.0", () => {
  console.log(`Makassar iPhone PWA running at http://0.0.0.0:${port}`);
});
