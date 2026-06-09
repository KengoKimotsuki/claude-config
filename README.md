# Claude Code 環境 引き継ぎキット

このリポジトリは、現在の Claude Code 環境を **別の人／別PC** にそのまま再現するための
dotfiles 方式の引き継ぎキットです。Git で継続的に同期できます。

---

## 何が含まれるか

| パス | 内容 |
|---|---|
| `payload/CLAUDE.md` | グローバル指示（Karpathy ガイドライン等） → `~/.claude/CLAUDE.md` |
| `payload/rules/` | コーディング規約 28 ファイル（common / python / typescript / web / data） → `~/.claude/rules/` |
| `payload/settings.shared.json` | 環境設定。**19 プラグイン**・**7 マーケットプレイス**・`effortLevel` 等（hooks は除外） |
| `install.sh` | 冪等インストーラ（バックアップ → 配置 → プラグイン導入） |
| `optional/pixel-agents/` | 任意の pixel-agents 連携フック（使う人だけ） |

### プラグイン（settings に定義 → install.sh が自動導入）

7 つの**公開** GitHub マーケットプレイス由来なので、受け取り側で再インストールできます:

`clarify` / `frontend-design` / `code-review` / `context7` / `code-simplifier` /
`playwright` / `marketing-skills` / `codex` / `claude-code-harness` /
`everything-claude-code` / `vercel` / `marketing` / `legal` / `data` / `finance` /
`productivity` / `product-management` / `bio-research` / `cowork-plugin-management`

---

## ⚠️ 含まれないもの（意図的に除外）

セキュリティと個人データ保護のため、以下は **絶対に共有しません**:

- **認証情報** … `~/.claude.json`（メール / 組織UUID / 課金情報）、`.credentials.json`、Keychain のトークン
- **作業履歴** … `projects/` / `history.jsonl` / `file-history/` / `session-data/` / `telemetry/`
- **pixel-agents トークン** … `~/.pixel-agents/server.json`

> 認証は引き継げません。受け取り側は自分の Claude アカウントで `claude` にログインします。

---

## 受け取り側の手順

```bash
# 1. このリポジトリを clone
git clone <このリポジトリのURL> claude-config
cd claude-config

# 2. インストール（既存設定は自動バックアップされます）
bash install.sh

# 3. Claude Code を再起動 → /plugin でプラグインを確認
```

`claude` CLI が未インストールなら、先に Claude Code を入れてから `install.sh` を再実行してください
（スクリプトは冪等なので何度でも安全に実行できます）。

---

## 継続同期（dotfiles 運用）

### 送る側：設定を更新したら再エクスポートして push

最新の `~/.claude` 設定をこのリポジトリに反映するには、リポジトリ直下で:

```bash
# CLAUDE.md と rules を取り込み
cp ~/.claude/CLAUDE.md payload/CLAUDE.md
rsync -a --delete ~/.claude/rules/ payload/rules/

# settings から hooks を除いて再生成
python3 - <<'PY'
import json, collections, os
s = json.load(open(os.path.expanduser('~/.claude/settings.json')))
s.pop('hooks', None)
order = ['enabledPlugins','extraKnownMarketplaces','syntaxHighlightingDisabled','effortLevel']
out = collections.OrderedDict((k, s[k]) for k in order if k in s)
for k, v in s.items():
    out.setdefault(k, v)
json.dump(out, open('payload/settings.shared.json','w'), ensure_ascii=False, indent=2)
PY

git add -A && git commit -m "chore: update claude config snapshot" && git push
```

### 受け取る側：更新を取り込む

```bash
git pull
bash install.sh   # 冪等なので再実行で最新化
```

---

## ホスティングの選択肢

- **GitHub のプライベートリポジトリ**（推奨） … `gh repo create claude-config --private --source=. --push`
- 社内 Git / GitLab
- 一回きりで良ければ ZIP 配布（`zip -r claude-config.zip .`）でも可

いずれの場合も、`.gitignore` により認証・履歴は除外されます。push 前に
`git status` で意図しないファイルが含まれていないか確認してください。
