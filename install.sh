#!/usr/bin/env bash
#
# Claude Code 環境 引き継ぎインストーラ
# --------------------------------------------------
# このスクリプトは冪等です（何度実行しても安全）。
#   1. 既存の ~/.claude 設定をタイムスタンプ付きでバックアップ
#   2. CLAUDE.md と rules/ を配置
#   3. settings.json に共有キー（プラグイン/マーケットプレイス/環境設定）をマージ
#      ※ 受け取り側の既存キー（hooks/permissions 等）は保持します
#   4. claude CLI で 7マーケットプレイスを追加し 19プラグインをインストール
#
# 使い方:   bash install.sh
# 配置先変更: CLAUDE_HOME=/path/to/.claude bash install.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PAYLOAD="$SCRIPT_DIR/payload"
TARGET="${CLAUDE_HOME:-$HOME/.claude}"
SHARED_SETTINGS="$PAYLOAD/settings.shared.json"

bold() { printf '\033[1m%s\033[0m\n' "$1"; }
info() { printf '  \033[36m›\033[0m %s\n' "$1"; }
ok()   { printf '  \033[32m✓\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m!\033[0m %s\n' "$1"; }

bold "Claude Code 環境を $TARGET にセットアップします"
mkdir -p "$TARGET"

# --- 1. バックアップ -----------------------------------------------------
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$TARGET/backups/handover-$STAMP"
backed_up=0
mkdir -p "$BACKUP"
for item in CLAUDE.md settings.json rules; do
  if [ -e "$TARGET/$item" ]; then
    cp -R "$TARGET/$item" "$BACKUP/" && backed_up=1
  fi
done
if [ "$backed_up" = "1" ]; then
  ok "既存設定をバックアップ: $BACKUP"
else
  rmdir "$BACKUP" 2>/dev/null || true
  info "既存の CLAUDE.md / settings.json / rules はなし（新規セットアップ）"
fi

# --- 2. CLAUDE.md と rules/ を配置 --------------------------------------
cp "$PAYLOAD/CLAUDE.md" "$TARGET/CLAUDE.md"
ok "CLAUDE.md を配置"
mkdir -p "$TARGET/rules"
cp -R "$PAYLOAD/rules/." "$TARGET/rules/"
ok "rules/ を配置（$(find "$PAYLOAD/rules" -type f | wc -l | tr -d ' ') ファイル）"

# --- 3. settings.json をマージ ------------------------------------------
python3 - "$TARGET/settings.json" "$SHARED_SETTINGS" <<'PY'
import json, sys, os
target_path, shared_path = sys.argv[1], sys.argv[2]
shared = json.load(open(shared_path))
target = {}
if os.path.exists(target_path):
    try:
        target = json.load(open(target_path))
    except Exception:
        target = {}
# 共有キーを上書きマージ。受け取り側の他キー（hooks/permissions 等）は保持
for k, v in shared.items():
    if k in ("enabledPlugins", "extraKnownMarketplaces") and isinstance(target.get(k), dict):
        merged = dict(target[k]); merged.update(v); target[k] = merged
    else:
        target[k] = v
json.dump(target, open(target_path, "w"), ensure_ascii=False, indent=2)
print("  \033[32m✓\033[0m settings.json をマージ（プラグイン/マーケットプレイス/環境設定）")
PY

# --- 4. マーケットプレイス追加 + プラグインインストール -----------------
if ! command -v claude >/dev/null 2>&1; then
  warn "claude CLI が見つかりません。プラグイン導入をスキップします。"
  warn "Claude Code をインストール後、再度このスクリプトを実行してください。"
else
  bold "マーケットプレイスを追加中..."
  while IFS=$'\t' read -r name source; do
    [ -z "$name" ] && continue
    if claude plugin marketplace add "$source" >/dev/null 2>&1; then
      ok "marketplace: $name ($source)"
    else
      info "marketplace: $name は追加済み or 取得失敗 → スキップ"
    fi
  done < <(python3 -c '
import json
d = json.load(open("'"$SHARED_SETTINGS"'"))
for name, info in d.get("extraKnownMarketplaces", {}).items():
    src = info.get("source", {})
    ref = src.get("repo", "") if src.get("source") == "github" else src.get("url", "")
    if ref:
        print(f"{name}\t{ref}")
')

  bold "プラグインをインストール中（19個・数分かかる場合があります）..."
  while IFS= read -r plugin; do
    [ -z "$plugin" ] && continue
    if claude plugin install "$plugin" >/dev/null 2>&1; then
      ok "$plugin"
    else
      info "$plugin はインストール済み or 失敗 → スキップ"
    fi
  done < <(python3 -c '
import json
d = json.load(open("'"$SHARED_SETTINGS"'"))
for p in d.get("enabledPlugins", {}):
    print(p)
')
fi

echo ""
bold "完了 ✅"
echo ""
info "次の手順:"
echo "    1. Claude Code を再起動（プラグインを反映するため）"
echo "    2. /plugin で 19 プラグインが有効か確認"
echo "    3. （任意）pixel-agents 連携を使う場合は optional/pixel-agents/README.md を参照"
echo ""
info "認証は引き継がれません。受け取り側で 'claude' を起動し各自ログインしてください。"
