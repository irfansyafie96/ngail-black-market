// tests/run.mjs — Runs pure Luau tests with the Luau CLI (no Roblox runtime).
// Usage: node tests/run.mjs
import { readFileSync, writeFileSync, unlinkSync, readdirSync, existsSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { tmpdir, homedir } from "node:os";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const shared = join(root, "src", "shared");
const testsDir = join(root, "tests");

function findLuau() {
	const local = join(homedir(), ".rokit", "bin", process.platform === "win32" ? "luau.exe" : "luau");
	if (existsSync(local)) return local;
	return "luau";
}

const modules = {
	GridUtils: join(shared, "GridUtils.luau"),
	FishConfig: join(shared, "FishConfig.luau"),
	RarityStyleUtils: join(shared, "RarityStyleUtils.luau"),
	GearConfig: join(shared, "GearConfig.luau"),
	EconomyUtils: join(shared, "EconomyUtils.luau"),
	BarterUtils: join(shared, "BarterUtils.luau"),
	MarketUtils: join(shared, "MarketUtils.luau"),
	KolamStateUtils: join(shared, "KolamStateUtils.luau"),
};

function buildPrelude() {
	let out = "";
	out += "local __modules = {}\n";
	out += "local __cache = {}\n";
	for (const [name, path] of Object.entries(modules)) {
		if (!existsSync(path)) continue;
		const source = readFileSync(path, "utf8").replace(/^return\s+/gm, "return ");
		out += `__modules["${name}"] = function()\n${source}\nend\n`;
	}
	out += `local function require(name)
	local cached = __cache[name]
	if cached ~= nil then return cached end
	local factory = __modules[name]
	if not factory then error("unknown test module: " .. tostring(name)) end
	local result = factory()
	__cache[name] = result
	return result
end
local __checks = 0
local function check(condition, message)
	__checks += 1
	if not condition then
		error("FAIL: " .. tostring(message), 2)
	end
end
Color3 = {
	fromRGB = function(r, g, b)
		return { r = r, g = g, b = b }
	end,
}
`;
	return out;
}

const luau = findLuau();
const files = readdirSync(testsDir).filter((f) => f.endsWith(".test.luau")).sort();
if (files.length === 0) {
	console.error("No tests found in tests/");
	process.exit(1);
}

let failed = 0;
for (const file of files) {
	const testSource = readFileSync(join(testsDir, file), "utf8");
	const bundlePath = join(tmpdir(), `ngail-${file}-${process.pid}.luau`);
	writeFileSync(bundlePath, buildPrelude() + testSource + "\nprint('PASS ' .. tostring(__checks) .. ' checks')\n");
	const result = spawnSync(luau, [bundlePath], { encoding: "utf8", cwd: root });
	try {
		unlinkSync(bundlePath);
	} catch {}
	const output = (result.stdout || "") + (result.stderr || "");
	const passed = result.status === 0 && output.includes("PASS ");
	if (passed) {
		console.log(`ok   ${file} (${output.trim().split("\n").pop()})`);
	} else {
		failed += 1;
		console.log(`FAIL ${file}`);
		console.log(output);
	}
}

if (failed > 0) {
	console.log(`\n${failed} of ${files.length} test files failed`);
	process.exit(1);
}
console.log(`\nAll ${files.length} test files passed`);
