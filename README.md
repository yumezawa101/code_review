# Claude Code + Codex Review

Claude Code でコーディング、Codex CLI (GPT-5.4) でコードレビューを行うワークフロー。

## 前提条件

- [Claude Code](https://claude.ai/code) がインストール済み
- [Codex CLI](https://github.com/openai/codex) がインストール済み (`codex-cli >= 0.63.0`)
- Codex の `strict` プロファイルが設定済み (read-only sandbox)

## セットアップ

Claude Code からコマンドと agent を使えるようにシンボリックリンクを作成:

```bash
# コマンド
ln -s /opt/prj/code-review/commands/codex-review.md ~/.claude/commands/codex-review.md

# Agent
ln -s /opt/prj/code-review/agents/codex-reviewer.md ~/.claude/agents/codex-reviewer.md
```

## 使い方

### スラッシュコマンド

Claude Code セッション内で:

```
/codex-review                    # 全変更をレビュー
/codex-review src/api/           # 特定ディレクトリの変更のみ
/codex-review --fix              # レビュー + CRITICAL/HIGH を自動修正
/codex-review --diff HEAD~3      # 直近3コミットをレビュー
```

### スクリプト直接実行

```bash
bash /opt/prj/code-review/scripts/codex-review.sh --cwd /path/to/project --output review.md
```

### Agent として使用

`/orchestrate` コマンドのチェーンに組み込み:

```
/orchestrate custom "tdd-guide,codex-reviewer,security-reviewer" "implement feature X"
```

## 構成

```
code-review/
  prompts/code-review.md      # Codex に送るレビュープロンプト
  scripts/codex-review.sh     # codex exec ラッパー
  commands/codex-review.md    # /codex-review コマンド定義
  agents/codex-reviewer.md    # Claude sub-agent 定義
```

## 仕組み

1. `git diff` で変更内容を取得
2. プロンプトテンプレート + diff + ファイル内容を組み立て
3. `codex exec -p strict -m gpt-5.4` で Codex を read-only モードで実行
4. 構造化レビュー結果 (CRITICAL/HIGH/MEDIUM/LOW) を取得
5. Claude が結果を処理し、`--fix` 指定時は修正を適用

## Code Sovereignty

- Codex はファイル書き込み権限なし (read-only sandbox)
- ファイル修正はすべて Claude Code が実施
- Codex の出力はアドバイザリとして扱い、Claude が判断して適用
