const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const assert = require("node:assert/strict");
const shadow = require("./predicate");

function windows(file) {
    const fd = fs.openSync(file, "r");
    try {
        const size = fs.fstatSync(fd).size;
        const buffer = Buffer.alloc(Math.min(size, 65536));
        const read = offset => buffer.toString("utf8", 0, fs.readSync(fd, buffer, 0, buffer.length, offset));
        return [read(0), read(size - buffer.length)];
    } finally {
        fs.closeSync(fd);
    }
}

// 真实样本目录（含私人对话，不进仓库）；没有就跳过
const samples = process.env.SHADOW_SAMPLES || "D:/Release/DarkKandaoMaster/_tmp/shadow_samples";
if (fs.existsSync(samples)) for (const [prefix, expected] of Object.entries({ "44cf1e3e": true, "85b0d30e": true, "6c368618": false })) {
    const files = fs.readdirSync(samples).filter(name => name.startsWith(prefix) && name.endsWith(".jsonl"));
    assert.ok(files.length, prefix);
    for (const name of files) {
        const result = shadow(...windows(path.join(samples, name)));
        console.log(name, result);
        assert.equal(result, expected);
    }
}

const prefix = "<conversation_history>\nThe conversation so far, each turn of it answered already.";
const user = content => JSON.stringify({ type: "user", message: { content } });
const cli = '{"entrypoint": "cli"}';
assert.ok(shadow(user(prefix), cli));
assert.ok(shadow(user([{ type: "text", text: "<system-reminder>\nCodebase and user instructions" }]), cli));
assert.ok(!shadow(user("你好 <system-reminder>\n"), cli));
// 首行超过 64KB 被截断：按原文前缀判断
assert.ok(shadow(user([{ type: "text", text: prefix + "x".repeat(100000) }]).slice(0, 65536), cli));
assert.ok(shadow(user([{ type: "text", text: "<system-reminder>\n" + "x".repeat(100000) }]).slice(0, 65536), cli));
assert.ok(!shadow(user([{ type: "text", text: "普通" + "x".repeat(100000) }]).slice(0, 65536), cli));
assert.ok(!shadow(user("普通消息") + "\n" + user(prefix), cli));
assert.ok(!shadow(user([{ type: "text", text: "普通消息" }, { type: "text", text: prefix }]), cli));
const protectedEntries = ["claude-vscode", "claude-desktop-3p", "sdk-cli"];
for (const entrypoint of protectedEntries) {
    assert.ok(!shadow(user(prefix), JSON.stringify({ entrypoint })));
}

const projects = path.join(os.homedir(), ".claude/projects");
let total = 0, hits = 0, unexpected = 0;
for (const dir of fs.readdirSync(projects, { withFileTypes: true })) {
    if (!dir.isDirectory()) continue;
    const folder = path.join(projects, dir.name);
    for (const name of fs.readdirSync(folder)) {
        if (!name.endsWith(".jsonl")) continue;
        const file = path.join(folder, name);
        const [head, tail] = windows(file);
        total++;
        if (!shadow(head, tail)) continue;
        hits++;
        const entries = new Set(Array.from((head + "\n" + tail).matchAll(/"entrypoint"\s*:\s*"([^"]+)"/g), m => m[1]));
        if (protectedEntries.some(entry => entries.has(entry))) {
            unexpected++;
            console.error(file, entries);
        }
        if (hits > 20) continue;
        const row = head.split("\n").map(line => {
            try { return JSON.parse(line); } catch { return null; }
        }).find(record => record?.type === "user");
        const content = row?.message?.content;
        const text = (Array.isArray(content) ? content.find(x => x?.type === "text")?.text : content) ?? "(首行超过 64KB，按原文前缀命中)";
        console.log(file, [...entries].join(","), JSON.stringify(text.slice(0, 80)));
    }
}
console.log({ total, hits, unexpected });
assert.equal(unexpected, 0);
