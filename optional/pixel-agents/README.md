# （任意）pixel-agents 連携フック

元の環境では、すべての Claude Code イベントをローカルの **pixel-agents** アプリへ転送するフックが設定されていました。

- `claude-hook.js` … イベントを `127.0.0.1:<port>/api/hooks/claude` へ POST するブリッジ（80行）
- 認証トークンは **このスクリプトには含まれず**、`~/.pixel-agents/server.json` 側で管理されます

## 共有 settings から除外した理由

このフックは **pixel-agents アプリを動かしている環境でのみ意味があります**。
アプリが無いと毎イベントごとに空振り（`server.json` を読めず即終了）し、無駄な node 起動が増えるだけなので、
共有 `settings.shared.json` からは外しています。

## pixel-agents を使う場合のみ、有効化する手順

1. pixel-agents アプリをインストールし、`~/.pixel-agents/server.json`（`port` と `token`）が生成されることを確認
2. このフックを配置:
   ```bash
   mkdir -p ~/.pixel-agents/hooks
   cp claude-hook.js ~/.pixel-agents/hooks/claude-hook.js
   ```
3. `~/.claude/settings.json` の `"hooks"` に以下を追加（各イベントで同じコマンドを呼ぶ形）:
   ```json
   {
     "type": "command",
     "command": "node \"$HOME/.pixel-agents/hooks/claude-hook.js\"",
     "timeout": 5
   }
   ```
   元環境では SessionStart / SessionEnd / Stop / PermissionRequest / Notification /
   UserPromptSubmit / PreToolUse / PostToolUse / PostToolUseFailure / SubagentStart /
   SubagentStop の 11 イベントに登録されていました。

> pixel-agents を使わないなら、このフォルダは無視して構いません。
