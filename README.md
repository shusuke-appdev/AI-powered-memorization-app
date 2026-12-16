# AI 暗記カード

## 本番Web版

[暗記カードを開く](https://memorization-web.shusukekitaoka1635.workers.dev)。招待済みGoogleアカウントでログインします。[利用ガイド](USER_GUIDE.md) と [Web版の開発・配信](web/README.md) を参照してください。

## 構成

法律の学習向けに、原文の `【】` で指定した語句を出題する。学習・編集・統計・復元は `web/` の React アプリで扱う。Web版は Google 認証を使い、Supabase の `study_api` が利用者別のデータを管理する。

- Web版の学習単位は原文または単独カード。日次の出題と評価は `study_private.assignments` に保存する。
- `app.py` は旧URLからWeb版への案内専用。ログインやDB接続は行わない。
- Python 3.12 の運用スクリプト、移行、旧データの保存契約と検証は維持する。旧版の `daily_assignments` は削除しない。
- ローカルでの検証は `.venv\Scripts\python.exe scripts\check.py` と、web/ での `npm test`、`npm run build`、`npm run test:browser`。ブラウザー検証は Chromium を用意して架空データで行う。

## 互換用データモデル概要

### users

| カラム | 用途 |
| --- | --- |
| id | ユーザーID |
| username | 表示名、ログイン選択名 |
| password_hash | 既存DBスキーマ互換用。アプリでは使用しない |
| api_key | 既存DBスキーマ互換用。アプリでは使用しない |
| daily_quota | 1日の復習上限 |
| created_at | 作成日時 |

### sessions

| カラム | 用途 |
| --- | --- |
| token | Cookieに保存するセッショントークン |
| user_id | ユーザーID |
| expires_at | 有効期限 |

### source_cards

| カラム | 用途 |
| --- | --- |
| id | 原文カードID |
| user_id | 所有者 |
| source_text | 元テキスト |
| title | タイトル |
| category | 科目 |
| card_type | 規範、判例、類型、知識 |
| created_at | 作成日時 |

### cards

| カラム | 用途 |
| --- | --- |
| id | 暗記カードID |
| user_id | 所有者 |
| source_id | 原文カードID |
| question | 問題文 |
| answer | 答え |
| title | タイトル |
| category | 科目 |
| card_type | 規範、判例、類型、知識 |
| rank | 重要度 |
| highlighted_keywords | 知識、類型カードのハイライト語 |
| ease_factor | SM-2難易度係数 |
| interval | 復習間隔 |
| repetitions | 連続正解回数 |
| next_review | 次回復習日 |
| blank_count | 穴埋め量の目安 |
| is_favorite | お気に入り |

### daily_assignments

| カラム | 用途 |
| --- | --- |
| id | 割当ID |
| user_id | 所有者 |
| assignment_date | ノルマ対象日 |
| card_id | 割当カード |
| source_id | 原文確認用の原文カードID |
| position | 当日の出題順 |
| completed_at | 完了時刻 |
| quality | 自己評価 |

## 関連資料

- `USER_GUIDE.md`: 利用者向け操作ガイド
- `ARCHITECTURE.md`: 構造、責務、データフロー
- `DEVELOPMENT.md`: 開発、設定、検証、運用メモ
- `CODE_AUDIT.md`: 総点検結果
- `IMPROVEMENT_PLAN.md`: 根本改修計画
- `OPERATOR_ACTIONS.md`: 運用者が実施する設定・確認作業
- `task.md`: 実行タスク一覧
