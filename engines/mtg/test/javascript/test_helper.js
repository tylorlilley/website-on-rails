/* What the tests of the pages' own code share. */
const assert = require("assert").strict, fs = require("fs"), path = require("path");

/* Runs one of the pages' scripts. `names` are what the tests use from it, and `page` has the parts of the
   browser that it needs. */
const load = (file, names = [], page = {}) => {
  const code = fs.readFileSync(path.join(__dirname, "../../app/views/mtg", file), "utf8");
  return new Function(...Object.keys(page), `${code}\nreturn { ${names} };`)(...Object.values(page));
};

/* Runs tests, listed by name, and says how many failed. A test can be async. */
const run = async tests => {
  let failed = 0;
  for (const [name, test] of Object.entries(tests)) {
    try { await test(); } catch (e) { failed++; console.log(`FAILED: ${name}\n${e.stack}\n`); }
  }
  console.log(`${Object.keys(tests).length} tests, ${failed} failed`);
  process.exit(failed ? 1 : 0);
};

module.exports = { assert, load, run };
