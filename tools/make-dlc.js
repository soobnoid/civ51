// Builds the mods in this repo into a "fake DLC" folder, which Civ V loads in
// multiplayer on every platform without MPPatch.
//
//   node tools/make-dlc.js                 build into dist/mp_civ51
//   node tools/make-dlc.js --install       also copy it into the game's DLC folder
//   node tools/make-dlc.js --uninstall     remove it from the game's DLC folder
//   node tools/make-dlc.js --game <dir>    use this Assets folder instead of searching
//   node tools/make-dlc.js --only "Sync Probe"   include only the named mod(s), comma separated
//
// How it works: the pack's manifest reuses Brave New World's app ID and key, so
// the game treats it as owned content, and gives it a higher priority than the
// expansion. The pack holds a copy of the expansion's InGame.lua with one
// LoadNewContext line per mod script, so the scripts load in every game.
//
// Database changes: XML files a mod names in <UpdateDatabase> are packed too.
// They are appended to a copy of the Mongolia DLC's unit file, which the pack
// then overrides by name, so they need the Mongolia DLC enabled. (A data file
// listed in the pack's own manifest is ignored by the game; that was tried.)
//
// Optional mods: a mod folder may hold a pack.json with "option", "label" and
// "help". The pack then adds a game option with that name to the setup
// screens, off by default, and loads the mod's scripts only in games where it
// is ticked. The host sets it in the multiplayer lobby like any other option.
// A mod without pack.json is loaded in every game.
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

function findAssets() {
  const given = arg('--game');
  if (typeof given === 'string') return given;
  const home = os.homedir();
  const game = "Sid Meier's Civilization V";
  const roots = [
    `C:/Program Files (x86)/Steam/steamapps/common/${game}`,
    `C:/Program Files/Steam/steamapps/common/${game}`,
    `${home}/Library/Application Support/Steam/steamapps/common/${game}/Civilization V.app/Contents`,
    `${home}/Library/Application Support/Steam/steamapps/common/${game}/Civilization V.app/Contents/Home`,
    `${home}/.local/share/Steam/steamapps/common/${game}`,
    `${home}/.steam/steam/steamapps/common/${game}`,
  ];
  for (const r of roots) {
    const a = findInsensitive(r, 'assets');
    if (a && findInsensitive(a, 'dlc/expansion2')) return a;
  }
  return null;
}

function tag(xml, name) {
  const m = xml.match(new RegExp(`<${name}>([^<]*)</${name}>`));
  return m ? m[1].trim() : null;
}

function readMods() {
  const only = typeof arg('--only') === 'string' ? arg('--only').split(',').map(s => s.trim().toLowerCase()) : null;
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
    const files = fs.readdirSync(full).filter(n => !n.endsWith('.template') && n !== 'pack.json' && !isData(n));
    let option = null;
    if (fs.existsSync(path.join(full, 'pack.json'))) {
      option = JSON.parse(fs.readFileSync(path.join(full, 'pack.json'), 'utf8'));
      if (!/^GAMEOPTION_[A-Z0-9_]+$/.test(option.option || '') || !option.label) {
        console.error(`${name}: pack.json needs "option" (GAMEOPTION_...) and "label".`); process.exit(1);
      }
    }
    mods.push({ name, dir: full, contexts, files, data, option });
  }
  return mods;
}

function main() {
  const assets = findAssets();
  if (!assets) {
    console.error('Could not find the game. Pass its Assets folder with --game <dir>.');
    process.exit(1);
  }
  const dlcDir = findInsensitive(assets, 'dlc');
  const installed = path.join(dlcDir, PACK_NAME);

  if (arg('--uninstall')) {
    if (fs.existsSync(installed)) { fs.rmSync(installed, { recursive: true }); console.log(`Removed ${installed}`); }
    else console.log(`Not installed: ${installed}`);
    return;
  }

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

  const mods = readMods();
  if (!mods.length) { console.error('No mods selected.'); process.exit(1); }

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
  const mongol = findInsensitive(exp2, 'dlc/dlc_01/gameplay/xml/civ5units_mongol.xml');
  if (mongol) {
    const stock = fs.readFileSync(mongol, 'utf8');
    const end = stock.lastIndexOf('</GameData>');
    fs.mkdirSync(path.join(out, 'gameplay'), { recursive: true });
    fs.writeFileSync(path.join(out, 'gameplay', 'civ5units_mongol.xml'),
      stock.slice(0, end) + '\t<!-- civ51 pack -->\r\n\t' + packData.join('\r\n\t') + '\r\n</GameData>\r\n');
  } else if (modData.length || optional.length) {
    console.error('The Mongolia DLC files were not found, so database changes and optional mods cannot be packed.');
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
    '\tprint("CIV51PACK id=@@ID@@ data=" .. tostring(data) .. " on=" .. table.concat(on, ",") .. " off=" .. table.concat(off, ","))',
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
    `    <Value language="en_US">${mods.map(m => m.name).join(', ')}</Value>`,
    '  </Description>',
    '  <UISkin name="Expansion2Primary" set="Expansion2" platform="Common">',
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
    hash.update(path.relative(out, f).replace(/\\/g, '/') + '\0');
    hash.update(fs.readFileSync(f, 'latin1').replace(/\r/g, ''), 'latin1');
    hash.update('\0');
  }
  const id = hash.digest('hex').slice(0, 12);
  const inGamePath = path.join(out, 'ui', 'ingame.lua');
  fs.writeFileSync(inGamePath, fs.readFileSync(inGamePath, 'latin1').replace('@@ID@@', id), 'latin1');

  console.log(`Game:  ${assets}`);
  console.log(`Data:  ${modData.length} database file(s)`);
  console.log(`Optional: ${optional.map(m => `${m.name} (${m.option.label})`).join(', ') || 'none'}`);
  console.log(`ID:    ${id}`);
  console.log(`Mods:  ${mods.map(m => m.name).join(', ')}`);
  console.log(`Loads: ${lines.length} script(s)`);
  console.log(`Built: ${out}`);

  if (arg('--install')) {
    fs.rmSync(installed, { recursive: true, force: true });
    fs.cpSync(out, installed, { recursive: true });
    console.log(`Installed: ${installed}`);
    console.log('Do not also enable the same mods in the Mods menu.');
  }
}

main();
