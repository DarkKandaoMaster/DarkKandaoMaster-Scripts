magpie 生成的影子会话会在 Claude Code 的 VS Code 历史列表中重复显示。

补丁复用扩展读取的 JSONL 首尾数据，隐藏入口为 cli、首条用户消息以 magpie 拼接的 `<conversation_history>` 或 `<system-reminder>` 开头的会话；终端里手敲的 cli 会话不受影响。

~~~sh
python patch.py           # 应用
python patch.py --check   # 查看状态
python patch.py --revert  # 还原
~~~

应用或还原后按 Ctrl+Shift+P → Developer: Restart Extension Host 重启扩展宿主生效。扩展更新后需重新应用补丁。
