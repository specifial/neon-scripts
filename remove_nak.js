const fs = require("fs");
let m = fs.readFileSync("manifest.json", "utf8");
const start = m.indexOf('    {\n      "id": "neon-anti-katana",');
const end = m.indexOf('    {\n      "id": "brainrot-spawner",');
if (start === -1 || end === -1 || end <= start) { console.error("markers not found"); process.exit(1); }
m = m.slice(0, start) + m.slice(end);
JSON.parse(m);
fs.writeFileSync("manifest.json", m, "utf8");
console.log("anti-katana entry removed, JSON valid");
