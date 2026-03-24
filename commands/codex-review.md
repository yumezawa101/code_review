---
description: Codex CLI (GPT-5.4) によるコードレビュー。変更内容を Codex に送信し、構造化レビュー結果を取得・適用します。
---

# Codex Code Review

Codex CLI (GPT-5.4) を使った外部コードレビュー。変更内容を Codex に送信し、CRITICAL/HIGH/MEDIUM/LOW の構造化レビューを取得します。

$ARGUMENTS

---

## Core Protocols

- **Code Sovereignty**: Codex はファイル書き込み権限なし。修正はすべて Claude が実施。
- **Read-Only Sandbox**: Codex は `strict` プロファイル (read-only sandbox) で実行。
- **Structured Output**: CRITICAL/HIGH/MEDIUM/LOW の severity ベースの出力。

---

## Execution Steps

### Step 1: Gather Changes

1. `git diff HEAD` で未コミットの変更を取得
2. 変更がなければ `git diff HEAD~1` で直前コミットの変更を取得
3. `$ARGUMENTS` でファイル/ディレクトリが指定されていればスコープを限定

### Step 2: Invoke Codex Review

レビュースクリプトをバックグラウンドで実行:

```
Bash({
  command: "bash /opt/prj/code-review/scripts/codex-review.sh --cwd \"$(pwd)\" --output /tmp/codex-review-$(date +%s).md",
  run_in_background: true,
  timeout: 600000,
  description: "Codex code review"
})
```

`$ARGUMENTS` にファイルパスが含まれる場合は `--files` オプションを追加。
`$ARGUMENTS` に `--diff` が含まれる場合は `--diff-source` オプションに渡す。

**TaskOutput で結果を待機** (timeout: 600000, 10分):
```
TaskOutput({ task_id: "<task_id>", block: true, timeout: 600000 })
```

### Step 3: Process Review Results

1. 出力ファイルを Read で読み取り
2. `[CRITICAL]`, `[HIGH]`, `[MEDIUM]`, `[LOW]` をパース
3. Verdict (APPROVE / WARNING / BLOCK) を確認
4. 結果をユーザーに構造化レポートで報告:

```markdown
## Codex Review Results

| Severity | Count |
|----------|-------|
| CRITICAL | N     |
| HIGH     | N     |
| MEDIUM   | N     |
| LOW      | N     |

Verdict: **APPROVE** / **WARNING** / **BLOCK**

### Findings
(各 finding の詳細をリスト)
```

### Step 4: Fix Loop (--fix 指定時のみ)

`$ARGUMENTS` に `--fix` が含まれる場合:

1. CRITICAL と HIGH の issue に対して修正を適用
2. 修正後、Step 2-3 を再実行 (最大2回)
3. 最終結果をレポート

`--fix` がない場合はレポートのみで終了。

---

## Usage Examples

```
/codex-review                    # 全変更をレビュー
/codex-review src/api/           # 特定ディレクトリの変更のみ
/codex-review --fix              # レビュー + CRITICAL/HIGH を自動修正
/codex-review --diff HEAD~3      # 直近3コミットをレビュー
```
