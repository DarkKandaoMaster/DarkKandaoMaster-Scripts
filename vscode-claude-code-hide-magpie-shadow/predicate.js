function __dkmShadow(head, tail) {
    const cli = /"entrypoint"\s*:\s*"cli"/;
    if (!cli.test(head) && !cli.test(tail)) return false;
    // magpie 桥接写的首条消息：续聊时带整段历史，新对话第一轮直接是 system-reminder；用户在终端手敲的 cli 会话不会这样开头
    const prefixes = ["<conversation_history>\nThe conversation so far, each turn of it answered already.", "<system-reminder>\n"];
    const raw = /"content"\s*:\s*(?:\[\s*\{[^{}]*?"text"\s*:\s*)?"(?:<|\\u003c)(?:conversation_history(?:>|\\u003e)\\nThe conversation so far, each turn of it answered already\.|system-reminder(?:>|\\u003e)\\n)/;
    for (const line of head.split("\n")) {
        if (!/"type"\s*:\s*"user"/.test(line)) continue;
        let row;
        // 影子会话首条消息带着整段历史，常超过扩展读入的 64KB，整行解析失败时按原文前缀判断
        try { row = JSON.parse(line); } catch { return raw.test(line.slice(0, 4096)); }
        if (row.type !== "user") continue;
        const content = row.message?.content;
        const text = Array.isArray(content) ? content.find(x => x?.type === "text")?.text : content;
        return typeof text === "string" && prefixes.some(p => text.startsWith(p));
    }
    return false;
}

module.exports = __dkmShadow;
