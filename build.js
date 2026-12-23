#!/usr/bin/env node
/*
 * Génère data.js et files/ à partir de manifest.json.
 * Usage : node build.js   (depuis le dossier neon-scripts-site)
 *
 * - copie les fichiers listés (loaders, scripts, versions Studio…) dans files/
 * - calcule taille, nombre de lignes et SHA-256
 * - embarque le texte des fichiers dans data.js pour que « Voir le code »
 *   fonctionne même en ouvrant index.html sans serveur (file://).
 */
"use strict";

const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

const SITE_DIR = __dirname;
const ROOT = path.resolve(SITE_DIR, "..");
const FILES_DIR = path.join(SITE_DIR, "files");

function sha256(buf) {
  return crypto.createHash("sha256").update(buf).digest("hex").toUpperCase();
}

function readSource(rel) {
  const abs = path.resolve(ROOT, rel);
  if (!fs.existsSync(abs)) throw new Error("Fichier introuvable : " + abs);
  const buf = fs.readFileSync(abs);
  const text = buf.toString("utf8");
  return {
    abs,
    buf,
    text,
    bytes: buf.length,
    lines: text.split(/\r?\n/).length,
    sha256: sha256(buf),
    filename: path.basename(rel),
  };
}

function main() {
  const manifestPath = path.join(SITE_DIR, "manifest.json");
  const manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"));

  fs.rmSync(FILES_DIR, { recursive: true, force: true });
  fs.mkdirSync(FILES_DIR, { recursive: true });

  const out = {
    generatedAt: new Date().toISOString(),
    filters: manifest.filters || [],
    scripts: [],
  };

  let totalFiles = 0;
  let totalBytes = 0;

  for (const s of manifest.scripts) {
    const entry = Object.assign({}, s, { loader: null, files: [] });
    if (!s.id) throw new Error("Entrée sans id dans manifest.json");
    if (s.status === "planned") {
      out.scripts.push(entry);
      continue;
    }

    const written = new Set();
    const addFile = (src, label, note) => {
      if (!written.has(src.filename)) {
        fs.writeFileSync(path.join(FILES_DIR, src.filename), src.buf);
        written.add(src.filename);
        totalFiles++;
        totalBytes += src.bytes;
      }
      return {
        filename: src.filename,
        label: label || src.filename,
        note: note || "",
        bytes: src.bytes,
        lines: src.lines,
        sha256: src.sha256,
        text: src.text,
      };
    };

    if (s.loaderFile) {
      const src = readSource(s.loaderFile);
      const file = addFile(src, s.loaderLabel || "Loader", "À coller dans Xeno : télécharge le script et le lance avec loadstring");
      file.label = s.loaderLabel || "Loader Xeno (loadstring)";
      entry.loader = file;
    }

    for (const f of s.files || []) {
      const src = readSource(f.file);
      entry.files.push(addFile(src, f.label, f.note));
    }

    if (s.loaderFile && entry.files.some((f) => f.filename === entry.loader.filename)) {
      throw new Error("Le loader ne doit pas être répété dans files[] (" + s.id + ")");
    }
    if (s.copyFile && !entry.files.some((f) => f.filename === s.copyFile)) {
      throw new Error("copyFile introuvable dans files[] : " + s.copyFile + " (" + s.id + ")");
    }
    if (!s.loaderFile && !s.copyFile) {
      throw new Error("Entrée sans loaderFile ni copyFile : " + s.id);
    }

    out.scripts.push(entry);
  }

  const js = "/* Généré par build.js depuis manifest.json — ne pas modifier à la main. */\nwindow.NEON_SITE = " + JSON.stringify(out) + ";\n";
  fs.writeFileSync(path.join(SITE_DIR, "data.js"), js, "utf8");

  console.log("data.js : " + out.scripts.length + " entrées | " + totalFiles + " fichiers | " + (Buffer.byteLength(js) / 1024).toFixed(1) + " Ko");
  for (const e of out.scripts) {
    if (e.status === "planned") {
      console.log("  prévu  " + e.id);
      continue;
    }
    if (e.loader) console.log("  loader " + e.id + " -> " + e.loader.filename + " (" + e.loader.bytes + " o, " + e.loader.sha256.slice(0, 12) + "…)");
    for (const f of e.files) console.log("  file   " + e.id + " -> " + f.filename + " (" + f.bytes + " o, " + f.sha256.slice(0, 12) + "…)");
  }
}

try {
  main();
} catch (err) {
  console.error("build.js : " + (err && err.message ? err.message : err));
  process.exit(1);
}
