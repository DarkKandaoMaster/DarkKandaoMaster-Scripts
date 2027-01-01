import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

MARK = "function __dkmShadow("
ANCHOR = re.compile(
    r'let (?P<hidden>[\w$]+)=(?P<original>!(?P<include>[\w$]+)&&[\w$]+'
    r'(?P<args>\((?P<read>[\w$]+)\((?P<data>[\w$]+)\.head\),(?P=read)\((?P=data)\.tail\)\)))'
    r'(?=;if\([\w$]+=\{statKey:(?P=data)\.statKey\?\?"",includeProgrammatic:(?P=include),isHidden:(?P=hidden),)'
)


def latest_extension():
    versions = {}
    for folder in (Path.home() / ".vscode/extensions").glob("anthropic.claude-code-*"):
        match = re.match(r"anthropic\.claude-code-(\d+)\.(\d+)\.(\d+)(?:-|$)", folder.name)
        if match and folder.is_dir():
            versions[tuple(map(int, match.groups()))] = folder
    if not versions:
        sys.exit("未找到 Claude Code 扩展")
    return versions[max(versions)] / "extension.js"


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--revert", action="store_true")
    options = parser.parse_args()
    path = latest_extension()
    backup = path.with_name("extension.js.shadow.bak")
    print(path)
    if options.revert:
        if not backup.is_file():
            sys.exit("未找到备份")
        shutil.copy2(backup, path)
        print("已还原，备份已保留")
        return

    source = path.read_bytes().decode("utf-8")
    if MARK in source:
        print("已打补丁" if options.check else "已打补丁，跳过")
        return
    hits = list(ANCHOR.finditer(source))
    if len(hits) != 1:
        sys.exit(f"锚点匹配 {len(hits)} 次，期望 1 次")
    if options.check:
        print("未打补丁，锚点唯一")
        return

    predicate = Path(__file__).with_name("predicate.js").read_text(encoding="utf-8")
    function = predicate.split("module.exports", 1)[0].strip()
    m = hits[0]
    replacement = f"let {m['hidden']}=({m['original']})||({function}){m['args']}"
    patched = source[:m.start()] + replacement + source[m.end():]
    if not backup.exists():
        shutil.copy2(path, backup)
    try:
        path.write_bytes(patched.encode("utf-8"))
        subprocess.run(["node", "--check", str(path)], check=True)
    except (OSError, subprocess.CalledProcessError) as error:
        path.write_bytes(source.encode("utf-8"))
        sys.exit(f"已还原原文件，补丁失败 {error}")
    print("已打补丁，node --check 通过")


if __name__ == "__main__":
    main()
