// Builds the mods in this repo into a "fake DLC" folder, which Civ V loads in
// multiplayer on every platform without MPPatch.
//
//   node tools/make-dlc.js                 build into dist/mp_civ51
//   node tools/make-dlc.js --install       also copy it into the game's DLC folder
//   node tools/make-dlc.js --uninstall     remove it from the game's DLC folder
//   node tools/make-dlc.js --game <dir>    use this game folder instead of searching
//   node tools/make-dlc.js --only "Sync Probe"   include only the named mod(s), comma separated
//   node tools/make-dlc.js --scenario scramble   build a scenario pack (see tools/scenarios/)
//   node tools/make-dlc.js --hashes        also list a hash per file, to find why two pack IDs differ
//   node tools/make-dlc.js --texture-test       colour forests and jungle, to see if textures can be replaced
//   node tools/make-dlc.js --user <dir>    the Civ V user folder, if --install cannot find it
//
// How it works: the pack's manifest reuses Brave New World's app ID and key, so
// the game treats it as owned content, and gives it a higher priority than the
// expansion. The pack holds a copy of the expansion's InGame.lua with one
// LoadNewContext line per mod script, so the scripts load in every game.
//
// Database changes: XML files a mod names in <UpdateDatabase> are packed too.
// They are appended to a copy of the expansion's game options file, which the
// pack then overrides by name. That file is among the last the game loads, so
// the changes see the complete database. (Two other routes were tried: a data
// file listed in the pack's own manifest is ignored by the game, and the
// Mongolia DLC's unit file loads before the expansion's own data.)
//
// Optional mods: a mod folder may hold a pack.json with "option", "label" and
// "help". The pack then adds a game option with that name to the setup
// screens, off by default, and loads the mod's scripts only in games where it
// is ticked. The host sets it in the multiplayer lobby like any other option.
// A mod without pack.json is loaded in every game.
//
// Map styles: pack.json may also hold "highlights", a list of tile highlight
// styles. They go into a copy of the game's Highlights.xml, which the pack
// overrides by name. A style with a stock name replaces the stock one.
//
// Version check: every pack holds tools/lua/civ51_packcheck.lua, which compares
// packs at the start of a multiplayer game. It uses the shared ID, a hash of
// this repo's own files only. The pack ID above also covers the copies of game
// files, which differ a little between Windows and Mac.
//
// Map scripts: the pack holds a copy of the expansion's MapmakerUtilities.lua
// with tools/lua/map-rounding.lua in front, so that every machine makes the
// same map. See that file for why.
//
// Textures: a loose texture in the pack does not replace one in the game's own
// archives. The game also reads a folder named Resource/Overrides, which does
// not normally exist, and gives it the same priority as a DLC's archives. The
// texture test goes there. The installer keeps a list of what it added, and
// removes exactly that on the next --install or --uninstall.
//
// Scenario packs: --scenario <name> packs a stock scenario, with the changes
// in tools/scenarios/<name>.js, so it can be hosted from the multiplayer
// lobby. Its database changes apply to every game while the pack is
// installed. Of this repo's mods only Sync Probe is included unless --only
// says otherwise. --install also copies the scenario's map into the user
// Maps folder; only the host needs it there.
//
// The copies of game files are made from your own install at build time. They
// are not kept in this repo. The same sources always give the same pack; the
// build prints a pack ID, and the game prints it to Lua.log, so players can
// check that their packs match.
//
// Everything is written in lower case because the Linux build is case
// sensitive and stores its own files that way.

const fs = require('fs');
const crypto = require('crypto');
const path = require('path');
const os = require('os');

const PACK_NAME = 'mp_civ51';             // must sort after "expansion2"
const PACK_GUID = '{5c1b7e0a-6d2f-4b83-9a51-c1f5e0d51a02}';
const repo = path.resolve(__dirname, '..');

function arg(name) {
  const i = process.argv.indexOf(name);
  return i >= 0 ? (process.argv[i + 1] || true) : null;
}

// Follows a relative path under root ignoring letter case; null if any part is missing.
function findInsensitive(root, relative) {
  let cur = root;
  for (const part of relative.split('/')) {
    if (!fs.existsSync(cur) || !fs.statSync(cur).isDirectory()) return null;
    const hit = fs.readdirSync(cur).find(n => n.toLowerCase() === part.toLowerCase());
    if (!hit) return null;
    cur = path.join(cur, hit);
  }
  return cur;
}

// Every folder Steam keeps games in: the usual places, and the libraries listed there.
function steamLibraries() {
  const home = os.homedir();
  const found = [
    'C:/Program Files (x86)/Steam',
    'C:/Program Files/Steam',
    `${home}/Library/Application Support/Steam`,
    `${home}/.local/share/Steam`,
    `${home}/.steam/steam`,
    `${home}/.steam/root`,
    `${home}/.var/app/com.valvesoftware.Steam/.local/share/Steam`,
    `${home}/snap/steam/common/.local/share/Steam`,
  ].filter(d => fs.existsSync(d));
  for (const d of [...found]) {
    const list = findInsensitive(d, 'steamapps/libraryfolders.vdf');
    if (!list) continue;
    for (const m of fs.readFileSync(list, 'utf8').matchAll(/"path"\s+"([^"]+)"/g)) found.push(m[1].replace(/\\\\/g, '/'));
  }
  return found;
}

// Where each build of the game keeps its files, inside its Steam folder. The
// native Linux build comes first: that folder can also hold an "Assets" left by
// the Windows build, which the Linux game never reads.
const LAYOUTS = [
  'steamassets/assets',
  'Civilization V.app/Contents/Assets/Assets',
  'Civilization V.app/Contents/Assets',
  'Civilization V.app/Contents/Home/Assets',
  'Assets',
];

function findAssets() {
  const given = arg('--game');
  const roots = typeof given === 'string' ? [given]
    : steamLibraries().map(l => findInsensitive(l, "steamapps/common/Sid Meier's Civilization V")).filter(Boolean);
  for (const r of roots) {
    // --game may name the Assets folder itself, or the game's folder.
    for (const layout of typeof given === 'string' ? ['', ...LAYOUTS] : LAYOUTS) {
      const a = layout ? findInsensitive(r, layout) : r;
      if (a && fs.existsSync(a) && findInsensitive(a, 'dlc/expansion2')) return a;
    }
  }
  return null;
}

function tag(xml, name) {
  const m = xml.match(new RegExp(`<${name}>([^<]*)</${name}>`));
  return m ? m[1].trim() : null;
}

function findUserDir() {
  const given = arg('--user');
  if (typeof given === 'string') return given;
  const home = os.homedir();
  const name = "Sid Meier's Civilization 5";
  const roots = [
    `${home}/Documents/My Games/${name}`,
    `${home}/OneDrive/Documents/My Games/${name}`,
    `${home}/Documents/Aspyr/${name}`,
    `${home}/Library/Application Support/${name}`,
    `${home}/.local/share/Aspyr/${name}`,
  ];
  return roots.find(r => fs.existsSync(r)) || null;
}

// The .dds files in one of the game's texture archives whose names match.
// Layout: version, "FPK_", 2 bytes, file count, then per file: name length,
// name padded to 4 bytes, 8 unknown bytes, size, offset.
function readArchive(file, pattern) {
  const b = fs.readFileSync(file);
  if (b.toString('latin1', 4, 8) !== 'FPK_') throw new Error(`${file} is not an FPK archive`);
  const found = [];
  let pos = 14;
  for (let i = b.readUInt32LE(10); i > 0; i--) {
    const length = b.readUInt32LE(pos);
    const name = b.toString('latin1', pos + 4, pos + 4 + length).toLowerCase();
    pos += 4 + Math.ceil(length / 4) * 4 + 8;
    const size = b.readUInt32LE(pos), offset = b.readUInt32LE(pos + 4);
    pos += 8;
    if (pattern.test(name)) found.push({ name, data: Buffer.from(b.subarray(offset, offset + size)) });
  }
  return found;
}

// Paints a DXT3 or DXT5 texture one flat colour. Each 16 byte block is 8 bytes of
// transparency, kept so that trees keep their shape, then 8 bytes of colour.
function paint(dds, rgb565) {
  if (dds.toString('latin1', 0, 4) !== 'DDS ' || !/^DXT[35]$/.test(dds.toString('latin1', 84, 88))) return false;
  for (let p = 128; p + 16 <= dds.length; p += 16) {
    dds.writeUInt16LE(rgb565, p + 8);
    dds.writeUInt16LE(rgb565, p + 10);
    dds.writeUInt32LE(0, p + 12);
  }
  return true;
}

function readMods(scenario) {
  const only = typeof arg('--only') === 'string' ? arg('--only').split(',').map(s => s.trim().toLowerCase())
    : scenario ? ['sync probe'] : null;
  const mods = [];
  for (const dir of fs.readdirSync(repo)) {
    const full = path.join(repo, dir);
    if (!fs.statSync(full).isDirectory()) continue;
    const template = fs.readdirSync(full).find(n => n.endsWith('.modinfo.template'));
    if (!template) continue;
    const xml = fs.readFileSync(path.join(full, template), 'utf8');
    const name = tag(xml, 'Name');
    if (only && !only.includes(name.toLowerCase())) continue;
    const contexts = [...xml.matchAll(/<EntryPoint type="InGameUIAddin" file="([^"]+)"/g)]
      .map(m => path.basename(m[1], path.extname(m[1])));
    const data = [...xml.matchAll(/<UpdateDatabase>([^<]+)<\/UpdateDatabase>/g)].map(m => m[1].trim());
    for (const d of data) {
      if (!/\.xml$/i.test(d)) { console.error(`${name}: ${d} is not XML. Only XML database files can be packed.`); process.exit(1); }
    }
    const isData = n => data.some(d => d.toLowerCase() === n.toLowerCase());
    const files = fs.readdirSync(full).filter(n => !n.startsWith('.') && !n.endsWith('.template') && n !== 'pack.json' && !isData(n));
    let option = null;
    if (fs.existsSync(path.join(full, 'pack.json'))) {
      option = JSON.parse(fs.readFileSync(path.join(full, 'pack.json'), 'utf8'));
      if (!/^GAMEOPTION_[A-Z0-9_]+$/.test(option.option || '') || !option.label) {
        console.error(`${name}: pack.json needs "option" (GAMEOPTION_...) and "label".`); process.exit(1);
      }
    }
    const highlights = (option && option.highlights) || [];
    for (const h of highlights) {
      if (!h.name || !h.type) { console.error(`${name}: each style in "highlights" needs a name and a type.`); process.exit(1); }
    }
    mods.push({ name, dir: full, contexts, files, data, option, highlights });
  }
  return mods;
}

function main() {
  const assets = findAssets();
  if (!assets) {
    console.error('Could not find the game, so nothing was built or installed. Pass its folder with --game <dir>: in Steam, right-click the game, Manage, Browse local files.');
    process.exit(1);
  }
  const dlcDir = findInsensitive(assets, 'dlc');
  const installed = path.join(dlcDir, PACK_NAME);

  const mapNote = path.join(installed, 'installed-map.txt');   // remembers a map copied into the user folder
  const removeMap = () => {
    if (!fs.existsSync(mapNote)) return;
    const p = fs.readFileSync(mapNote, 'utf8').trim();
    if (p && fs.existsSync(p)) { fs.rmSync(p); console.log(`Removed ${p}`); }
  };

  const overrides = path.join(findInsensitive(path.dirname(assets), 'resource') || path.join(path.dirname(assets), 'Resource'), 'Overrides');
  const textureNote = path.join(installed, 'installed-textures.txt');   // remembers files added to Resource/Overrides
  const removeTextures = () => {
    if (!fs.existsSync(textureNote)) return;
    const names = fs.readFileSync(textureNote, 'utf8').split('\n').filter(Boolean);
    for (const n of names) fs.rmSync(path.join(overrides, path.basename(n)), { force: true });
    if (fs.existsSync(overrides) && !fs.readdirSync(overrides).length) fs.rmdirSync(overrides);
    console.log(`Removed ${names.length} texture(s) from ${overrides}`);
  };

  if (arg('--uninstall')) {
    removeMap();
    removeTextures();
    if (fs.existsSync(installed)) { fs.rmSync(installed, { recursive: true }); console.log(`Removed ${installed}`); }
    else console.log(`Not installed: ${installed}`);
    return;
  }

  let scenario = null, scenarioDir = null;
  if (typeof arg('--scenario') === 'string') {
    const file = path.join(__dirname, 'scenarios', arg('--scenario') + '.js');
    if (!fs.existsSync(file)) { console.error(`No such scenario: ${arg('--scenario')}`); process.exit(1); }
    scenario = require(file);
    scenarioDir = findInsensitive(assets, scenario.source);
    if (!scenarioDir) { console.error(`${scenario.name}: files not found in the game install.`); process.exit(1); }
  }
  // Reads a file from the install and applies patches to it.
  const patched = (p, name, patches) => {
    if (!p) { console.error(`${scenario.name}: ${name} not found.`); process.exit(1); }
    let text = fs.readFileSync(p, 'latin1');
    for (const patch of patches || []) {
      const count = patch.find instanceof RegExp ? (text.match(new RegExp(patch.find.source, 'g')) || []).length : text.split(patch.find).length - 1;
      if (count !== 1) {
        console.error(`${scenario.name}: expected exactly one "${patch.find}" in ${name}. The game file differs from the one this patch was written for.`);
        process.exit(1);
      }
      text = patch.find instanceof RegExp ? text.replace(patch.find, patch.replace) : text.replace(patch.find, () => patch.replace);
    }
    return text;
  };
  const scenarioFile = name => patched(findInsensitive(scenarioDir, name.toLowerCase()), name, (scenario.patches || {})[name]);

  const exp2 = findInsensitive(assets, 'dlc/expansion2');
  const exp2Pkg = fs.readdirSync(exp2).find(n => n.toLowerCase().endsWith('.civ5pkg'));
  const stockInGame = findInsensitive(exp2, 'ui/ingame/ingame.lua');
  if (!exp2Pkg || !stockInGame) {
    console.error('Brave New World files not found under ' + exp2);
    process.exit(1);
  }
  const pkgXml = fs.readFileSync(path.join(exp2, exp2Pkg), 'utf8');
  const steamApp = tag(pkgXml, 'SteamApp'), key = tag(pkgXml, 'Key');
  const priority = Number(tag(pkgXml, 'Priority') || 200) + 100;

  const mods = readMods(scenario);
  if (!mods.length && !scenario) { console.error('No mods selected.'); process.exit(1); }

  const out = path.join(repo, 'dist', PACK_NAME);
  fs.rmSync(out, { recursive: true, force: true });
  fs.mkdirSync(path.join(out, 'ui'), { recursive: true });

  const seen = new Map();
  const lines = [];
  for (const mod of mods) {
    for (const f of mod.files) {
      const lower = f.toLowerCase();
      if (seen.has(lower)) {
        console.error(`Two mods both contain a file named ${lower} (${seen.get(lower)} and ${mod.name}).`);
        process.exit(1);
      }
      seen.set(lower, mod.name);
      fs.copyFileSync(path.join(mod.dir, f), path.join(out, 'ui', lower));
    }
    for (const c of mod.contexts) lines.push({ name: c.toLowerCase(), option: mod.option ? mod.option.option : null });
  }

  if (scenario) {
    for (const f of scenario.ui) {
      const lower = f.toLowerCase();
      if (seen.has(lower)) { console.error(`${scenario.name} and ${seen.get(lower)} both contain ${lower}.`); process.exit(1); }
      seen.set(lower, scenario.name);
      fs.writeFileSync(path.join(out, 'ui', lower), scenarioFile(f), 'latin1');
    }
    for (const c of scenario.contexts) lines.push({ name: c.toLowerCase(), option: null });
    for (const f of scenario.frontend || []) {
      fs.mkdirSync(path.join(out, 'frontend'), { recursive: true });
      fs.writeFileSync(path.join(out, 'frontend', path.basename(f.from)), patched(findInsensitive(assets, f.from), f.from, f.patches), 'latin1');
    }
  }

  // Version check, with an ID that is the same on every platform.
  const shared = crypto.createHash('sha256');
  const include = (name, file) => shared.update(name + '\0' + fs.readFileSync(file, 'latin1').replace(/\r/g, '') + '\0', 'latin1');
  const luaDir = path.join(__dirname, 'lua');
  for (const f of ['civ51_packcheck.lua', 'map-rounding.lua']) include(f, path.join(luaDir, f));
  for (const mod of [...mods].sort((a, b) => (a.name < b.name ? -1 : 1))) {
    shared.update(`mod ${mod.name} ${mod.option ? mod.option.option : ''}\0`);
    for (const f of [...mod.files, ...mod.data].sort()) include(f.toLowerCase(), path.join(mod.dir, f));
  }
  if (scenario) include('scenario', path.join(__dirname, 'scenarios', arg('--scenario') + '.js'));
  const sharedId = shared.digest('hex').slice(0, 8);
  fs.writeFileSync(path.join(out, 'ui', 'civ51_packcheck.lua'),
    fs.readFileSync(path.join(luaDir, 'civ51_packcheck.lua'), 'latin1').replace('@@SHARED@@', sharedId), 'latin1');
  fs.writeFileSync(path.join(out, 'ui', 'civ51_packcheck.xml'), '<?xml version="1.0" encoding="utf-8"?>\r\n<Context>\r\n</Context>\r\n');
  lines.push({ name: 'civ51_packcheck', option: null });

  // Tile highlight styles.
  const styles = mods.flatMap(m => m.highlights);
  if (styles.length) {
    const stock = findInsensitive(assets, 'overlays/highlights.xml');
    if (!stock) { console.error('Overlays/Highlights.xml was not found, so map styles cannot be packed.'); process.exit(1); }
    let xml = fs.readFileSync(stock, 'latin1');
    for (const style of styles) {
      const line = '<style ' + Object.entries(style).map(([k, v]) => `${k}="${v}"`).join(' ') + '/>';
      const old = new RegExp(`<style name="${style.name}"[^>]*/>`);
      xml = old.test(xml) ? xml.replace(old, () => line) : xml.replace('</Highlights>', () => `    ${line}\r\n</Highlights>`);
    }
    fs.mkdirSync(path.join(out, 'overlays'), { recursive: true });
    fs.writeFileSync(path.join(out, 'overlays', 'highlights.xml'), xml, 'latin1');
  }

  // Map scripts that give the same map on every build.
  {
    const stock = findInsensitive(exp2, 'gameplay/lua/mapmakerutilities.lua');
    if (!stock) { console.error('MapmakerUtilities.lua was not found, so maps would differ between Mac and other players.'); process.exit(1); }
    fs.mkdirSync(path.join(out, 'gameplay'), { recursive: true });
    fs.writeFileSync(path.join(out, 'gameplay', 'mapmakerutilities.lua'),
      fs.readFileSync(path.join(__dirname, 'lua', 'map-rounding.lua'), 'latin1') + '\r\n' + fs.readFileSync(stock, 'latin1'), 'latin1');
  }

  // Texture test: each kind gets its own colour, to show which file is drawn where.
  const textures = [];
  if (process.argv.includes('--texture-test')) {
    // The game draws the "_2" files. The set without it, in TerrainTextures, seems to be left over.
    const pattern = /^(forest|jungle)_(overlay_)?(africa|america|asia|europe|generic)(_2)?\.dds$/;
    for (const name of ['terraintextures', 'upgrade1textures']) {
      const archive = findInsensitive(path.dirname(assets), `resource/dx9/${name}.fpk`);
      if (!archive) { console.error(`Resource/DX9/${name}.fpk was not found, so there are no textures to test with.`); process.exit(1); }
      for (const t of readArchive(archive, pattern)) {
        const colour = t.name.includes('_overlay_') ? 0xFFE0 : t.name.startsWith('forest') ? 0xF81F : 0x07FF;
        if (!paint(t.data, colour)) { console.error(`${t.name} is not in the expected format.`); process.exit(1); }
        textures.push(t);
      }
    }
    console.log(`Texture test: ${textures.length} files. Forest is pink, jungle is cyan, their overlays are yellow.`);
  }

  // Database changes.
  const inner = xml => {
    const m = xml.match(/<GameData>([\s\S]*)<\/GameData>/);
    if (!m) { console.error('A database file has no <GameData> element.'); process.exit(1); }
    return m[1].trim();
  };
  const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  const modData = [];
  for (const mod of mods) {
    for (const d of mod.data) {
      modData.push(`<!-- ${mod.name}: ${d} -->\r\n\t` + inner(fs.readFileSync(path.join(mod.dir, d), 'utf8')));
    }
  }
  const packData = ['<Defines>\r\n\t\t<Row Name="CIV51_PACK">\r\n\t\t\t<Value>1</Value>\r\n\t\t</Row>\r\n\t</Defines>'];
  const optional = mods.filter(m => m.option);
  if (optional.length) {
    const key = o => 'TXT_KEY_' + o.option.replace(/^GAMEOPTION_/, 'GAME_OPTION_');
    packData.push('<GameOptions>\r\n' + optional.map(m =>
      `\t\t<Row>\r\n\t\t\t<Type>${m.option.option}</Type>\r\n\t\t\t<Description>${key(m.option)}</Description>\r\n\t\t\t<Help>${key(m.option)}_HELP</Help>\r\n\t\t</Row>`).join('\r\n') + '\r\n\t</GameOptions>');
    packData.push('<Language_en_US>\r\n' + optional.map(m =>
      `\t\t<Row Tag="${key(m.option)}">\r\n\t\t\t<Text>${esc(m.option.label)}</Text>\r\n\t\t</Row>\r\n\t\t<Row Tag="${key(m.option)}_HELP">\r\n\t\t\t<Text>${esc(m.option.help || m.option.label)}</Text>\r\n\t\t</Row>`).join('\r\n') + '\r\n\t</Language_en_US>');
  }
  packData.push(...modData);
  let textRows = 0;
  if (scenario) {
    for (const d of scenario.data) {
      packData.push(`<!-- ${scenario.name}: ${d} -->\r\n\t` + inner(scenarioFile(d)));
    }
    if (scenario.extraData) packData.push(`<!-- ${scenario.name}: added by civ51 -->\r\n\t` + scenario.extraData);
    // Text: copy each prefixed entry over the stock entry of the same name, per language.
    const textDir = findInsensitive(assets, scenario.textDir);
    const walkXml = dir => fs.readdirSync(dir).sort().flatMap(n => {
      const p = path.join(dir, n);
      return fs.statSync(p).isDirectory() ? walkXml(p) : /\.xml$/i.test(n) ? [p] : [];
    });
    const byTable = new Map();
    const rowRe = new RegExp(`<Row Tag="${scenario.textPrefix}([^"]+)"([^>]*)>([\\s\\S]*?)</Row>`, 'g');
    for (const f of walkXml(textDir)) {
      const xml = fs.readFileSync(f, 'latin1');
      if (!xml.includes(scenario.textPrefix)) continue;
      for (const block of xml.matchAll(/<(Language_[A-Za-z_]+)>([\s\S]*?)<\/\1>/g)) {
        const rows = byTable.get(block[1]) || [];
        for (const r of block[2].matchAll(rowRe)) rows.push(`\t\t<Replace Tag="TXT_KEY_${r[1]}"${r[2]}>${r[3]}</Replace>`);
        byTable.set(block[1], rows);
      }
    }
    for (const [table, rows] of [...byTable].sort()) {
      if (!rows.length) continue;
      textRows += rows.length;
      packData.push(`<${table}>\r\n${rows.join('\r\n')}\r\n\t</${table}>`);
    }
    for (const f of scenario.gameplay) {
      fs.mkdirSync(path.join(out, 'gameplay'), { recursive: true });
      fs.writeFileSync(path.join(out, 'gameplay', f.toLowerCase()), scenarioFile(f), 'latin1');
    }
    fs.mkdirSync(path.join(out, 'map'), { recursive: true });
    let map = fs.readFileSync(findInsensitive(scenarioDir, scenario.map.toLowerCase()), 'latin1');
    for (const patch of scenario.mapPatches || []) {   // the map is binary, so a patch must keep the length
      if (patch.find.length !== patch.replace.length || map.split(patch.find).length !== 2) {
        console.error(`${scenario.name}: cannot patch "${patch.find}" in the map.`);
        process.exit(1);
      }
      map = map.replace(patch.find, () => patch.replace);
    }
    fs.writeFileSync(path.join(out, 'map', scenario.mapName), map, 'latin1');
  }
  const hook = findInsensitive(exp2, 'gameplay/xml/gameinfo/civ5gameoptions_expansion2.xml');
  if (hook) {
    const stock = fs.readFileSync(hook, 'latin1');
    const end = stock.lastIndexOf('</GameData>');
    fs.mkdirSync(path.join(out, 'gameplay'), { recursive: true });
    fs.writeFileSync(path.join(out, 'gameplay', 'civ5gameoptions_expansion2.xml'),
      stock.slice(0, end) + '\t<!-- civ51 pack -->\r\n\t' + packData.join('\r\n\t') + '\r\n</GameData>\r\n', 'latin1');
  } else if (modData.length || optional.length || scenario) {
    console.error('The expansion game options file was not found, so database changes and optional mods cannot be packed.');
    process.exit(1);
  }

  // A script that is also enabled through the Mods menu is skipped here, so it never runs twice.
  const loader = [
    '',
    '',
    '-- civ51: scripts loaded from the pack. Optional ones only when their game option is ticked.',
    'do',
    '\tlocal data = false',
    '\tfor row in DB.Query("SELECT Name FROM Defines WHERE Name = \'CIV51_PACK\'") do',
    '\t\tdata = true',
    '\tend',
    '\tlocal fromMods = {}',
    '\tfor addin in Modding.GetActivatedModEntryPoints("InGameUIAddin") do',
    '\t\tlocal name = string.match(string.lower(addin.File), "([^/\\\\]+)%.xml$")',
    '\t\tif name then fromMods[name] = true end',
    '\tend',
    '\tlocal on, off = {}, {}',
    `\tfor _, script in ipairs({ ${lines.map(l => l.option ? `{ "${l.name}", "${l.option}" }` : `{ "${l.name}" }`).join(', ')} }) do`,
    '\t\tlocal name, option = script[1], script[2]',
    '\t\tif fromMods[name] or (option and PreGame.GetGameOption(option) ~= 1) then',
    '\t\t\ttable.insert(off, name)',
    '\t\telse',
    '\t\t\ttable.insert(g_uiAddins, ContextPtr:LoadNewContext(name))',
    '\t\t\ttable.insert(on, name)',
    '\t\tend',
    '\tend',
    `\tprint("CIV51PACK id=@@ID@@ shared=${sharedId} data=" .. tostring(data) .. " on=" .. table.concat(on, ",") .. " off=" .. table.concat(off, ",") .. " difficulty=" .. tostring(Game.GetHandicapType()))`,
    'end',
    '',
  ].join('\r\n');
  const inGame = fs.readFileSync(stockInGame, 'utf8').replace(/\s*$/, '');
  fs.writeFileSync(path.join(out, 'ui', 'ingame.lua'), inGame + loader);

  fs.writeFileSync(path.join(out, PACK_NAME + '.civ5pkg'), [
    '<?xml version="1.0" encoding="utf-8"?>',
    '<Civ5Package>',
    `  <GUID>${PACK_GUID}</GUID>`,
    `  <SteamApp>${steamApp}</SteamApp>`,
    '  <Version>1</Version>',
    `  <Priority>${priority}</Priority>`,
    `  <Key>${key}</Key>`,
    '  <PTags>',
    '    <Tag>Version</Tag>',
    '  </PTags>',
    '  <Name>',
    '    <Value language="en_US">civ51 pack</Value>',
    '  </Name>',
    '  <Description>',
    `    <Value language="en_US">${[scenario && scenario.name, ...mods.map(m => m.name)].filter(Boolean).join(', ')}</Value>`,
    '  </Description>',
    '  <UISkin name="Expansion2Primary" set="Expansion2" platform="Common">',
    ...(scenario && (scenario.frontend || []).length ? ['    <Skin>', '      <Directory>frontend</Directory>', '    </Skin>'] : []),
    '    <GameplaySkin>',
    '      <Directory>ui</Directory>',
    '    </GameplaySkin>',
    '  </UISkin>',
    '</Civ5Package>',
    '',
  ].join('\r\n'));

  // Pack ID: a hash of every file name and its content, ignoring line-ending style.
  const hash = crypto.createHash('sha256');
  const walk = dir => fs.readdirSync(dir).sort().flatMap(n => {
    const p = path.join(dir, n);
    return fs.statSync(p).isDirectory() ? walk(p) : [p];
  });
  for (const f of walk(out)) {
    const name = path.relative(out, f).replace(/\\/g, '/');
    const content = fs.readFileSync(f, 'latin1').replace(/\r/g, '');
    hash.update(name + '\0');
    hash.update(content, 'latin1');
    hash.update('\0');
    if (process.argv.includes('--hashes')) {
      console.log(`${crypto.createHash('sha256').update(content, 'latin1').digest('hex').slice(0, 12)}  ${content.length}  ${name}`);
    }
  }
  const id = hash.digest('hex').slice(0, 12);
  const inGamePath = path.join(out, 'ui', 'ingame.lua');
  fs.writeFileSync(inGamePath, fs.readFileSync(inGamePath, 'latin1').replace('@@ID@@', id), 'latin1');

  console.log(`Game:  ${assets}`);
  console.log(`Data:  ${modData.length} database file(s)`);
  console.log(`Optional: ${optional.map(m => `${m.name} (${m.option.label})`).join(', ') || 'none'}`);
  console.log(`ID:    ${id}`);
  console.log(`Shared ID: ${sharedId} (the same on every platform; players must match)`);
  if (scenario) console.log(`Scenario: ${scenario.name} (${scenario.data.length} database files, ${textRows} text entries)`);
  console.log(`Mods:  ${mods.map(m => m.name).join(', ') || 'none'}`);
  console.log(`Loads: ${lines.length} script(s)`);
  console.log(`Built: ${out}`);

  if (arg('--install')) {
    removeMap();
    removeTextures();
    const taken = textures.filter(t => fs.existsSync(path.join(overrides, t.name)));
    if (taken.length) { console.error(`${overrides} already holds ${taken[0].name}, which this tool did not put there. Nothing was installed.`); process.exit(1); }
    fs.rmSync(installed, { recursive: true, force: true });
    fs.cpSync(out, installed, { recursive: true });
    console.log(`Installed: ${installed}`);
    if (textures.length) {
      fs.writeFileSync(textureNote, textures.map(t => t.name).join('\n') + '\n');
      fs.mkdirSync(overrides, { recursive: true });
      for (const t of textures) fs.writeFileSync(path.join(overrides, t.name), t.data);
      console.log(`Textures: ${overrides}`);
    }
    if (scenario) {
      const user = findUserDir();
      if (!user) {
        console.log(`Could not find the Civ V user folder. To host, copy ${path.join(out, 'map', scenario.mapName)} into its Maps folder, or pass --user <dir>.`);
      } else {
        const dest = path.join(user, 'Maps', scenario.mapName);
        fs.mkdirSync(path.dirname(dest), { recursive: true });
        fs.copyFileSync(path.join(out, 'map', scenario.mapName), dest);
        fs.writeFileSync(mapNote, dest);
        console.log(`Map: ${dest}`);
      }
    }
    console.log('Do not also enable the same mods in the Mods menu.');
  }
}

main();
