# Progress — AI暗記カードアプリ

## 最終更新: 2026-12-28

## 2026-12-28　作業記録の統合と手元の main の同期準備

- [PR #9](https://github.com/shusuke-appdev/AI-powered-memorization-app/pull/9) と [PR #10](https://github.com/shusuke-appdev/AI-powered-memorization-app/pull/10) の統合後、手元の main は GitHub より14コミット古かった。同期前に136ファイル、削除済み22件の一覧、Gitの履歴とインデックスをGit管理外に保存し、元の内容と照合した。
- GitHubの `fa1d6d1` と比較し、改行形式を除く差分はこの作業記録だけだった。過去の公開結果と検証記録をここにまとめた。アプリの再配信や通知設定の変更は不要。

## 2026-12-28　通知をオフのまま公開後の確認を完了

- 本人の希望で個人設定を変更せず、実送信なし。メール・プッシュ希望者、登録端末、配信履歴は各0件。公開ファイル10点の再照合と定時処理の成功を確認。
- Git管理外の .states/habit-close.cjs で公開ビルドを隔離し、画面幅360・390・1280で両方オフ、時刻08:00と20:00、設定の自動書き込みなしを確認。.states/habit-close.ts の外部通信を許可しないDeno模擬試験で受理、失効、完了、未登録を確認。計画書35版・調査資料28版。実機受信・同期と長期効果は未確認。

## 2026-12-28　メール通知を本番で有効化

- PR #10 を統合。main fa1d6d1 のCI・標準チェック・Deno試験2件成功。Webソース差分なし。配信中のWebは 311bf152 のメール有効ビルド mail-production-311bf152.zip。旧 habits-production はメール無効。公開10ファイル一致、health_check.py 成功。
- 本番 habit-reminders v3。v2 は Deno.env.set 非対応で起動失敗、配信用 main.ts から照合用IDを渡して復旧。再配信時は tools/habits/README.md を参照し、照合用IDを維持する。Apps Scriptの prepareReminders で再確認可能。鍵は転記しない。
- 専用Gmailの権限付与、接続、5分トリガー1件、初回00:07の正常終了、00:05の日次集計を確認。メール初期値08:00、プッシュ20:00、利用者による有効化が必要。確認時のメール登録と配信は各0件。実機受信・同期と効果測定は未確認。計画書34版・調査資料27版に反映。

## 2026-12-27　習慣化機能を本番公開

- 既存の作業ツリーを維持し、公開用の .states/habits-release でPR #9を統合。main 311bf152、検証版 db5b7161。CI成功。既存の作業ツリーから直接再配信しない。
- 検証・本番に習慣化SQLと通知関数を反映。本番では習慣化SQLと tools/habits/vault.sql をまとめて適用。保守用アカウントの試験をロールバックし、残存カード0件。追加4列を除き全利用者のバックアップ内容が一致。本番配信10ファイル、認証拒否3例、health_check.py と5分ジョブの成功を確認。
- プッシュは利用者が端末登録と有効化を行う。鍵ペアはVault内で管理し、定時処理からは使い捨てコードで起動。日本時間0時5分の記録は初回自動実行未確認。専用Gmail開設済み。Git管理外の .states/mail-setup.gs はアカウント照合・接続確認・定時処理の重複防止を模擬検証済み。prepareReminders の照合用IDに対応するサーバー側の認証と check 応答、Apps Scriptの承認、送信設定、Web再配信、実機受信・同期、効果測定が残る。計画書32版・調査資料26版に反映。

## 2026-12-27　習慣化機能のローカル実装・検証

- 作業ツリーの既存差分を維持。Web画面、統計、通知設定、Web Push用の静的ファイルと `supabase/migrations/20261221010000_habits.sql`、`supabase/functions/habit-reminders/`、`tools/habits/` を追加・更新。既存の未追跡ファイルを含むため、公開用の差分を分離する際は直近の公開版と照合する。
- 先取り分の補充では元の問題を候補から除いた。日次と自由の重複、原文内の持ち越し、週境界、自動出題、先取り前後の件数、送信枠、端末解除、履歴の復元を隔離検証。Python標準チェック73件、Corepack経由のnpm test 18件（過去の隔離バックアップ復元を含む）、npm run build、Denoの模擬送信1件、Chromium 1228のブラウザー機能39件が成功。最終のカレンダー修正は3画面で再確認。
- 速度試験は開発サーバーで120秒超過。架空応答を使うローカルViteプレビューで同じ試験が成功（p95は日次1338ms、自由1941ms、評価235ms）。公開先や実機の測定値ではない。
- ローカル試験時点では外部環境は未変更。専用Gmail作成、権限付与、実DB・関数・定時処理の適用、iPhoneとPCへの受信・同期、配信と公開は未実施。準備・停止は `tools/habits/README.md` を参照。未訪問日の記録には定時処理の稼働が必要。

## 2026-12-16　Web版の重要度別出題とカード管理

- 作業前のmainは手元のorigin/mainより8コミット古い。Webの既存差分を比較して7fc65c8相当の実装を基準に改修。ブランチやインデックスを変更していない。web/、追加SQL、追加テストは未追跡のため、今後の反映時は対象ファイルを確認する。
- 日次の新規割当だけに20〜100％を適用。選択したカードの訂正を維持し、未出題と苦手箇所を配分。管理の一覧・詳細、一括編集、各画面と移行前バックアップを改善。旧Streamlitの画面を削除し、旧URLの案内を残した。旧画面の退避先はGit管理外の .states/legacy-before-1216.zip。
- Python 73件、Web 11件、通常ブラウザー33件と別枠の速度試験1件、ビルドが成功。詳細は CODE_AUDIT.md。画面例は .states/verified-list-*.png。
- [Issue #7](https://github.com/shusuke-appdev/AI-powered-memorization-app/issues/7) 完了。分離した .states/rank-release の [PR #8](https://github.com/shusuke-appdev/AI-powered-memorization-app/pull/8) をマージした。main・公開中の release.json・配信用の複製は b97bb38c。PR CI 49777177857、main CI 49820691396、公開後のHealth Check 49823828594が成功。元の作業ツリーは既存の未コミット差分を保全し、origin/mainを更新。
- 検証環境を再開し、ranked_reviewを検証 20261216142832、本番 20261216144446 として適用。リポジトリの20261216010000_ranked_review.sqlと両環境のSQLが一致した。履歴番号の違いに注意し、重複適用しない。公開前の .states/release-rehearsal/rank-preflight-20261216T103723Z.json を隔離復元し、公開後も3利用者分の内容が一致した。原文545件、カード2,727枚、復習229件、旧割当1,930件。
- 検証・本番の専用アカウントでDB関数を試験し、途中保存、再送、一括編集、割当固定、次回の穴数を確認。試験をロールバックし残留0件。公開直後の初回確認は失敗。再試験で6経路、旧URL転送2件、静的ファイル5件、Google入口と匿名拒否が成功。公開版のPC幅とスマホ幅で架空応答を使った操作10件も成功。本人のGoogleログインと実機2台での同期は未実施。

## 1穴ずつの演習と運用改修（2026-11-19）

- 元の作業ツリーを保全し、現行の `main`（`302b1cd`）を基にした `.states/memorization-refinement` の `codex/memorization-study-refinement` で実装。日次復習と自由演習を1穴単位にし、穴別評価・再開・最終確定を分けた。原文再生成はプレビュー上部から保存可能。DB取得の分割、スマホの下部ナビ、聞き流しの廃止、旧StreamlitからGoogle認証のあるWeb版への案内、利用ガイド・コード監査を更新した。
- Python標準チェック98件、Web・隔離DB・本番バックアップの隔離復元9件、ブラウザー21件。390pxの通信・CPU制限下で20回測った95パーセンタイルは、日次復習6.21秒 → 1.40秒、自由演習6.20秒 → 1.85秒、穴評価の画面更新0.24秒。
- 無料の検証用Supabaseに追加マイグレーション `20261119025151` と `20261119030016` を適用。架空の原文545件・カード2,727枚で初回JSONは日次復習1,281 B、自由演習22,695 B。測定用の利用者・招待・原文・カードはいずれも残留0件。現行の検証・本番WebはHTTP 200、Googleプロバイダーは有効、匿名の学習RPCは401。
- 本番の最新バックアップをGit管理外の `.states/release-rehearsal/refinement-preflight-20261119T025813Z.json` に保存。SHA-256 は `944e190f0af859531b7435fb532ad116de381c32a0fe158ffbaa2be3a5224aa8`。3利用者分をそれぞれ空の隔離DBに復元し、原文545件、カード2,727枚、Web復習129件、旧割当1,930件を含む内容が一致した。本番の公開設定・DBに変更は加えていない。
- GitHub反映・CI通過後の配信・専用Googleアカウントの紐付けは承認済み。[Issue #3](https://github.com/shusuke-appdev/AI-powered-memorization-app/issues/3) と [PR #4](https://github.com/shusuke-appdev/AI-powered-memorization-app/pull/4) を作成。GitHub上の `cf43047` のソースが手元のコミットと一致することを照合した。検証用の配信ZIPを組み立て、マニフェストと5ファイルのSHA-256を照合した。
- [PRのCI](https://github.com/shusuke-appdev/AI-powered-memorization-app/actions/runs/44495016032) と [マージ後のCI](https://github.com/shusuke-appdev/AI-powered-memorization-app/actions/runs/44495547786) のPython・Webジョブは成功。`main` の `a8c879e` を取得し、検証済みのソースと一致することを確認。本番用ZIPは `.states/release-rehearsal/memorization-production-a8c879e.zip`。マニフェスト、5ファイルのハッシュ、同一内容の直接URL用HTML、本番DBへの接続先を照合した。
- Cloudflareの本人認証を通過。WranglerのバージョンAPIは403だったため、Cloudflareの公式手順で既存の検証Workerへ配信した。検証版 `cf43047` の主要6 URL、静的ファイル5件のハッシュ、旧URLの転送2件、Googleログイン設定、匿名拒否を照合した。切り戻し用の旧検証・本番ZIPは更新前の配信と一致していた。
- 検証Supabaseに専用Googleアカウントを招待し、空の `codex-maintenance` を用意した。本人の初回ログイン後に紐付ける。Cloudflareの403 / 1010を受けた監視を修正し、新しい監視処理が現在の検証版で成功することを確認した。本番の元データを再取得し、隔離復元済みのバックアップと一致することを確認。Issue #3は継続中。
- 監視を修正した [PR #5](https://github.com/shusuke-appdev/AI-powered-memorization-app/pull/5) のCIと [マージ後のCI](https://github.com/shusuke-appdev/AI-powered-memorization-app/actions/runs/44499094464) は成功。本番用の最新配信ZIPは `.states/release-rehearsal/memorization-production-f919bcb.zip`。監視以外の配信ファイルは照合済みの旧候補と一致する。Chromeで検証版からGoogle認証の入口まで確認。専用アカウントの初回ログインから再開する。
- 検証専用Googleアカウントの初回ログインを確認し、専用の `codex-maintenance` に紐付けた。架空の原文「実機確認用・3つの穴」1件と当日期日のカード1枚を作成。PCで①◯・②△、スマホで③×、両端末の完了と次回復習日を確認する手順を案内した。本番のCloudflare認証と最新ZIPのハッシュを再確認した。
- 検証版でPCの①◯・②△からスマホの③×へ引き継げることを確認。DBの確定結果は3穴・次回11月20日で、両端末の画面とも一致。試験後に架空原文・カード・復習対象・履歴の残留0件を確認した。
- 本番DBに `20261119025151`・`20261119030016` を適用。検証版・リポジトリとSQLのハッシュが一致し、適用後の利用者データ全件も隔離復元済みのバックアップと一致。Cloudflareの既存本番Workerに `f919bcb` を配信し、主要6 URL、配信ハッシュ、旧URL転送、Google認証設定、匿名拒否を照合した。本番の実機確認に向け、専用アカウントの招待まで実施。
- 本番でもPCで①◯・②△を保存後、スマホで③×を確定し、両端末の完了表示と次回復習日が一致した。DBで11月19日分の3穴と次回11月20日を確認。確認用原文・カード、復習対象、翌日自動生成分を含む割当を削除し、本番・検証の両方で残留0件。本番の原文545件・カード2,727枚を再確認した。
- 11月20日に公開ヘルスチェックが成功し、稼働版・リモートの `main`・成功したCIが `f919bcb` と一致。[Issue #3](https://github.com/shusuke-appdev/AI-powered-memorization-app/issues/3) を完了として閉じた。

## 完了済み

### Web版の本番切り替え

- 本番と検証で同じ招待済みGoogleアカウントによる実ログインを確認した。既存の原文・カード・日次割当を持つ唯一の利用者に本人の本番Googleアカウントを紐付けた。公開Auth APIでGoogle有効、招待済みの紐付け1件、匿名学習RPC拒否を再確認した。
- 旧Streamlit版による原文・カード・日次割当・利用者データへの書き込みをDBで停止した。参照権限とセッションの操作権限を確認した。切り戻し用に元の書き込み権限を戻すSQLを `.states/release-rehearsal/production-restore-legacy-writes.sql` に保管した。Web版で書き込みが始まった後の切り戻しでは、先に新しい復習履歴を保全する。
- 書き込み停止後の最終スナップショット `production-cutover-snapshot-20261118T101025Z.json` は事前確認と全件一致。SHA-256 は `367cef2aeec3e2f678d60282096f24c24aad33337744dc81e3084c741d50504c`。本番の再生成を1回実行し、原文538件を再生成、形式上の例外7件を維持。新規1,575枚、引き継ぎ39枚、参照保管1,096枚、演習対象1,631枚。
- 適用後のバックアップ `production-cutover-verified-20261118T101137Z.json` で、原文545件の本文、移行前のカード1,152枚の問題・答え・復習状態・お気に入り、旧日次割当1,930件を照合した。SHA-256 は `55feb4166ff064ea7eadaed565e3ac67c6dcc94587138cc7f081009969a843f0`。本番バックアップはいずれもGit管理外の `.states/release-rehearsal/` に保管した。
- [本番Web版](https://memorization-web.shusukekitaoka1635.workers.dev) の7 URLがHTTP 200。実ブラウザーでカード管理、本日のノルマ、自由演習545件、タイプ指定504件への絞り込みと、2穴それぞれの◯・△・×を確認した。利用者の評価を保存せず、自由演習の条件画面へ戻した。旧版は参照用。無料プランで公開した。

### 本番反映までの準備と検証

- 検証用SupabaseのDB側検証は完了。本番・検証が属するSupabase組織とCloudflare Workersの契約は Free。Google Auth Platformに検証用OAuthクライアント「暗記カード 検証」を作成済み。コールバックは `https://jyxtyxjqcbusgnwpupuj.supabase.co/auth/v1/callback`。
- 承認後、検証用Supabaseで `study_private.check_invitation` を Before User Created フックとして有効化。検証トップを Site URL とし、トップと6画面を戻り先に登録した。Googleアカウントを1件だけ `study_private.invitations` に保存し、当該アカウントは許可、未招待は403、Authユーザー0件をDBで確認した。
- 利用者がGoogleのシークレットをSupabaseへ登録。公開Auth APIでGoogleが有効、招待済みアカウント1件のGoogle実ログインとメール確認をDBで確認した。検証用DBに限り、招待済みアカウントを空の学習領域 `staging-google-workspace` へ紐付けた。ブラウザーでログイン状態のまま「本日のノルマ」と「自由演習」を読み込めた。紐付け1件、原文・カード0件を再確認した。
- Cloudflareの修正版を配信済み。トップと6画面の直接アクセスがすべてHTTP 200で同じアプリを返し、JSは検証用DBを参照し、CSPと `X-Content-Type-Options` が有効であることを確認した。
- 本番反映の承認後、最新の本番スナップショットを取得して2回読み直し、隔離復元済みのデータと全件一致を確認した。原文545件、カード1,152件、日次割当1,930件。Git管理外の `.states/release-rehearsal/production-preflight-20261118T094508Z.json` に保存。SHA-256 は `b4aaa1c603db50120c8ffec7bfcd75f952ad6c20e765abaf6a265da0c907564b`。
- 本番DBに2件の加算マイグレーションを適用し、SQLハッシュを照合して管理APIが記録した版をリポジトリの版 `20261116071017` と `20261116071044` に揃えた。既存データの件数、匿名RPC拒否、以前と同じ権限での旧版再生成を確認。`scripts/check.py` は96件、Webの型検査・テスト5件、`scripts/live_smoke.py` は成功し、整備用の原文・カードに残りなし。
- [PR #2](https://github.com/shusuke-appdev/AI-powered-memorization-app/pull/2) をマージし、`main` の先頭が `302b1cda876c9829802444a5d1baf462a3275dbc` と一致することを確認した。[main CI](https://github.com/shusuke-appdev/AI-powered-memorization-app/actions/runs/44280279595) のPython・Webジョブは成功。Webビルド元とDBマイグレーションの26ファイルが `main` と一致した。
- 本番の新規登録前フック、固定リダイレクト7件、招待1件を設定し、未招待は403。Cloudflareは初回ZIPを自動名 `still-smoke-1cd8` で配信したため予定URLが404だった。本番ビルドとのバイト一致を確認後、Worker名を `memorization-web` に変更し、CSPと本番ビルドの配信を確認した。

### 検証用Supabaseへの適用とドラフトPR（2026-11-18）
- 無料の検証プロジェクト `AI memorization App Staging` に基礎スキーマと新規マイグレーション2件を適用。架空データで原文保存、途中再開、二重送信、利用者間の分離を実SupabaseのDBで確認し、試験をロールバックした。利用者・カードの残留は0件。公開キーでの匿名RPCは401、Googleプロバイダーは未有効化。検証先を指定したWebビルドは成功。
- [ドラフトPR #2](https://github.com/shusuke-appdev/AI-powered-memorization-app/pull/2) を作成。[GitHub CI](https://github.com/shusuke-appdev/AI-powered-memorization-app/actions/runs/44210667876) はPythonとWebの両ジョブが成功。ローカルの変更は作業ツリーにも残している。

### 実データでの隔離移行リハーサル（2026-11-17）
- 稼働中の本番Supabaseから読み取り専用で原文545件、暗記カード1,152件、日次割当1,930件を取得。本文を含むスナップショットはGit管理外の `.states/release-rehearsal/` に保管。
- 隔離DBで原文538件を再生成し、39枚を引き継ぎ、1,575枚を作成、1,096枚を参照保管。不正または未指定の穴マーカーがある原文7件は従来カードを維持。既存カードの本文・答え・復習状態・お気に入りと、日次割当1,930件の一致を確認。
- 同じ移行計画を再実行して結果が一致すること、移行後の完全バックアップを別の空DBに復元して全件一致することを確認。標準チェック96件、Webビルド、Webテスト5件も再実行して成功。

### 原文単位の復習と新Web版のローカル実装（2026-11-16）
- Streamlit版の再生成を上部の保存ボタンと1枚ずつのプレビューに変更。保存失敗時の入力保持、別タブ編集との競合検知、一致カードの進捗保持、置換カードの旧履歴保管、日付をまたいだ答えの先出し防止を追加。旧形式の知識・類型を復元する際は未使用の答えを整理し、警告を表示する。
- `web/` に原文ごとの日次割当、半数の穴を隠す組み合わせ、穴別評価と当日途中保存、弱点の解き直し、名前付きの自由演習条件、ミニテスト、管理、統計、聞き流し、バックアップを実装。新旧URLとデータ切替の要点を `web/README.md` に記録。
- 加算マイグレーション2件と全原文の移行CLIを追加。PGliteの隔離DBで置換の競合、既存ID・当日完了・履歴の継承、所有者分離、途中保存、二重送信、再生成の再実行、完全バックアップの別DB復元を検証。
- 標準チェック96件、Webの型検査・ビルド、Webのローカルテスト5件を確認。架空データを使ったChromiumで、新Web版の390px・1280pxの6ケースと、Streamlit版の20枚プレビューの上部保存・再試行を両幅で確認した。

### 全コードレビューの指摘是正（2026-09-24）
- **公開範囲**: Streamlit Cloud の対象アプリを「Only specific people can view this app」に変更。所有者ブラウザでアプリのログイン画面を確認し、CookieなしのアクセスがCloudの共有ゲートへリダイレクトされることを確認した。
- **データと画面**: 通常編集で復習進捗・お気に入りを送信／更新しないよう変更。原文のみのバックアップ復元と編集、重複スキップ時の不要な原文除外、ログインセッション作成失敗時の状態・Cookie消去、紐づく問題・答えの検索とNULLカテゴリの「その他」表示を実装。Supabase migration `20260923085046_preserve_review_progress_and_restore_source_only` は実DBに適用済み。
- **検証**: `scripts/check.py` は依存整合性、compileall、Ruff、pytest 93件が成功。`scripts/live_smoke.py` は `codex-maintenance` で進捗保持、原文のみのインポートと編集を含め成功し、一時原文の残骸0件と実DBの件数不変を確認した。`git diff --check` も成功。
- **復旧資料と残件**: 移行前の論理バックアップと生データのJSONを `.states/` に保管した。既存の旧仕様カードがあるため論理バックアップ全体の再インポートは成功せず、別環境での完全復元は未実証。Cloud の Python 設定は 3.13 で、リポジトリの 3.12 基準と相違する。

### スマホUI・二重描画・更新性能の総合改修（2026-09-22）
- **テーマとスマホ表示**: 独自ダークモード状態と全体色上書きを廃止し、アプリ独自カード／プレビュー／バッジ／完了表示／音声プレイヤーだけを `prefers-color-scheme` 対応トークンで配色。固定350pxサイドバーと折りたたみ禁止を撤去し、スマホの標準収納ナビ、44px以上の操作領域、1列化されたフォームを確認した。
- **選択画面だけを描画**: メインタブを固定URL（`/review`, `/add`, `/listen`, `/manage`, `/stats`）の上部ナビへ移行し、各画面をfragment化。未認証時も同URLをログイン画面へ安全に解決する。カード管理は科目別DB取得、選択科目のみの描画、20件ページングへ変更した。
- **二重更新の解消**: ログイン、登録、ログアウト、ノルマ変更、回答表示・評価をコールバック化。Cookie操作は保留キューから次回冒頭で1回だけ処理し、ログアウト待機を削除。カード保存は成功時だけフォーム／プレビューを消去して完了通知を1回表示し、失敗時は入力を保持する。
- **互換性と警告整理**: DBスキーマ、RPC、カード形式、日次割当互換性を維持。空ラベルを修正し、`use_container_width` を `width="stretch"`、音声プレイヤー埋め込みを `st.iframe` へ移行した。ライト／ダーク双方のカラートークンへWCAGコントラスト自動検査を追加した。
- **検証**: `scripts/check.py` の依存整合性、compileall、Ruff、pytest 86件が全成功。AppTestで選択ページ／選択科目だけの実行、ログイン状態分離、Cookie操作1回、保存成功後プレビュー0件・通知1件、保存失敗時の保持を確認。390×844とデスクトップの実ブラウザでログイン、復習、追加、管理、聞き流し、統計、サイドバー、固定URL、ダーク配色、横切れ・不可視文字・旧画面残留なしを確認し、ブラウザconsoleエラー／警告0件。`scripts/live_smoke.py` は `codex-maintenance` で一時データの作成・読込・削除と残骸0件まで成功した。
- **実行環境上の注意**: Codex内蔵ブラウザでは `streamlit-cookies-controller` のCookieがブラウザ完全再読み込み後に保持されないため、その経路の永続ログインだけは通常ブラウザ相当として未確認。アプリ内遷移と認証直後の二重描画防止は確認済みで、未認証の固定URLは404ではなくログインへ戻る。

### Supabase復元とHealth Check頻度変更（2026-08-16）
- **障害原因と復元**: 2026-08-13のGitHub Actions失敗は、repository secrets不足ではなく、Free PlanのSupabaseプロジェクトが `INACTIVE` となりDNS解決できなかったことが原因。project `zozsikyinpasapuxjbtg` を復元し、`ACTIVE_HEALTHY` とSupabase読み取り成功を確認した。
- **自動停止の軽減**: `.github/workflows/health.yml` の定期実行を3日に1回から8時間ごと（1日3回）へ変更。読み取りはFree Planの自動停止を避けるためのbest-effortであり、停止回避を保証せず、接続失敗も抑制しない。
- **運用文書**: `DEVELOPMENT.md` と `OPERATOR_ACTIONS.md` にJSTの実行時刻、保証範囲、失敗時の扱いを反映した。既存の `workflow_dispatch`、repository secrets名、読み取り専用チェックは維持した。
- **検証**: ローカルの `scripts/health_check.py` と `scripts/live_smoke.py` が成功。`scripts/check.py` は依存整合性、compileall、Ruff、pytest 76件がすべて成功。GitHub Actionsの手動run `31926236265` でもSupabase DNS・読み取り・GitHub CLI/API確認がすべて成功した。

### Supabase CLI基準化とFreeプラン用バックアップ（2026-08-01）
- **実行環境**: BIOSのSVM有効化後、Windows側で `VirtualizationFirmwareEnabled=True` を確認。WSL 2.7.11.0とDocker Desktop 4.84.0（Engine 29.6.2）を導入し、Supabase CLIが必要とするDocker実行環境を復旧した。
- **CLI基準化**: Supabase CLI 2.111.0でproject `zozsikyinpasapuxjbtg` をlinkし、`migration fetch` 後にローカル・リモート8件のmigration versionが完全一致することを `migration list --linked` で再確認した。通常のmigration式 `db pull` は履歴開始前に作られた基礎テーブルをshadow DBで再現できず安全に停止したため、remote migration履歴を変更せず `db pull --declarative` を使用し、現行public schemaを `supabase/database/` へ取得した。
- **バックアップ**: 対象organizationはFreeプランのためプラットフォーム管理の日次バックアップ一覧は提供対象外。公式CLI `db dump` で `.states/supabase_schema_20260801.sql`（29,056 bytes、SHA-256 `27935aa3812fd3235ca7792aad0fae10058acd4dd892c19563d5fd0e88660f6b`）、`.states/supabase_data_20260801.sql`（355,098 bytes、SHA-256 `a9bd382dd28c68ce5ddba8f3c41be9f4216dabf62128fe32dadcebc72a63e75f`）、`.states/supabase_roles_20260801.sql`（358 bytes、SHA-256 `4350a72b5ec109888e740c17f3eb4da2fcd95ab73af26499538ed0bf615db543`）を作成した。3ファイルはいずれも `.gitignore` の `.states/` 対象で、データダンプは機密情報を含み得るためローカル保管とする。
- **検証**: `db pull --declarative` の再実行は警告なしで成功し、`db lint --linked --schema public --level warning` は `No schema errors found`。`scripts/check.py` は依存整合性、compileall、Ruff、pytest 76件がすべて成功し、`git diff --check` も成功した。

### 全コードレビュー是正とトランザクション境界の導入（2026-08-01）
- **ユーザー分離**: ログアウトと別ユーザーへの切替前にユーザー依存のStreamlit状態を全消去し、原文取得を必ず所有者付きにした。ユーザー名の空白除去、長さ、予約名もDBアクセス前に検証する。
- **カード入力**: `CardDraft` / `SourceBundleCommand`、厳密な `【】` パーサー、決定的な5穴分割、カードごとの正しい `blank_count` を導入。穴埋め型をまたぐ直接変更は再生成プレビュー必須にした。
- **DB原子性**: `supabase/migrations/` を開始し、日次割当同期、復習完了、原文束の保存・削除、バックアップインポートを `SECURITY INVOKER` RPCでトランザクション化した。実行権限は `service_role` のみに限定し、所有者・属性・範囲制約と複合外部キー用インデックスを追加した。
- **インポートとエラー**: JSON v1/v2、参照、必須値、ファイル内重複、`reset_progress` を事前確認する `ImportPreview` を追加。0件更新/削除とmigration欠落を区別し、画面には安全な文言と参照番号だけを表示する。
- **移行前確認**: Supabaseを `ACTIVE_HEALTHY` へ復旧し、重複ユーザー名・異ユーザー参照・属性/進捗異常が0件であることを確認。既存の知識/類型カード4件に解答値が残る旧仕様データは自動修正せず保持した。秘密情報とセッションを除く論理バックアップを `.states/pre_migration_backup_20260801T021220Z.json` に作成（SHA-256 `8cc3d295ab21fcb917358ffba5a0a45ece31079912d642c4cb697c58e3fc3a03`）。
- **検証**: `scripts/check.py` は依存整合性、compileall、Ruff、pytest 76件が警告なしで成功。読み取り専用health check、`codex-maintenance` のlive smoke（失敗インポートの全件ロールバック・割当同期・2スレッド同時復習の原子性/冪等性・削除・残骸0件）、実ブラウザのログイン/本日のノルマ/カード管理/カード追加/ログアウトを確認した。

### Codexリポジトリ指示の追加（2026-07-28）
- `AGENTS.md` を新設し、Streamlit/Python 3.12、Supabase秘密情報、読み取り専用ヘルスチェック、`codex-maintenance`、`daily_assignments`互換性、標準release gateだけをrepo固有ルールとして記録した。
- グローバルな作業手順やWindows実行環境の詳細は重複させず、Codex global guidanceと専用Skillsへ委ねた。
- 検証: Markdown差分の`git diff --check`に合格。実効指示の確認はCodex再起動後の新しいタスクで行う。

### GitHub/Supabase運用ヘルスチェック追加（2026-07-04）
- **GitHub Actions対策**: `Health Check` workflowを追加し、3日に1回と手動実行でGitHub CLI/APIとSupabase接続を読み取り専用で確認するようにした。`SUPABASE_URL` / `SUPABASE_KEY` はGitHub repository secretsから渡し、push/PRでは実行しない。
- **Supabase停止対策**: `scripts/health_check.py` を追加し、secrets未設定、Supabase DNS失敗、Supabase読み取り失敗、GitHub CLI未導入/未認証/API失敗を分類して表示するようにした。secret値は出力しない。
- **CI更新**: 既存CIの `actions/checkout` をv7、`actions/setup-python` をv6へ更新し、`compileall` 対象に `scripts` を追加した。`scripts/check.py` も同じく `scripts` を構文検証対象にした。
- **運用文書**: `DEVELOPMENT.md` と `OPERATOR_ACTIONS.md` に、GitHub secrets設定、手動ヘルスチェック、失敗時の見方、Supabase Free Plan停止時の復元後確認を追記した。
- **検証**: `pytest tests\test_health_check.py -q` は7件成功。`scripts/check.py` は依存整合性、compileall、Ruff format/lint、pytest（54件）すべて成功。`scripts/health_check.py` はローカルsecretsでSupabase DNS/読み取りとGitHub CLI/API確認に成功。`gh workflow run health.yml` はworkflow未pushのため未実行。

### カード管理ランク統合と整備用ユーザー整理（2026-07-01）
- **ランク統合**: カード管理画面で、原文カード配下の暗記カードごとの個別ランク選択をやめ、原文カードと紐づく暗記カードを1つの「重要度ランク」で扱うようにした。既存データでランクが混在する場合は最高ランクを代表値として表示し、保存時に全紐づきカードへ同期する。
- **再生成改善**: 原文を変更していない場合は「変更した原文からカードを再生成」を表示しないようにした。再生成カードは変更前グループのランクを引き継ぎ、保存ボタンは変更なしなら secondary 表示かつ非活性にした。
- **整備用ユーザー**: ライブDB上の空ユーザー `test_user_2cdaa6d9` を `codex-maintenance` に改名し、空の `testuser` とそのセッションを削除した。`Andy Jones` はテストユーザーと断定しないため残した。今後の `scripts/live_smoke.py` は `codex-maintenance` を固定で使い、ログイン画面には表示しない。
- **検証**: `pytest tests\test_auth.py tests\test_manage_page_sorting.py tests\test_card_workflows.py -q` は18件成功。`scripts/check.py` は依存整合性、compileall、Ruff format/lint、pytest（47件）すべて成功。`scripts/live_smoke.py` で `codex-maintenance` を使ったログイン、セッション、カード、原文、復習進捗、日次割当、削除を確認。Streamlitを一時起動し、`http://localhost:8502` のHTTP 200も確認。

### Supabase停止復旧とDNSエラー表示改善（2026-06-25）
- **障害原因**: FreeプランのSupabaseプロジェクトが `INACTIVE` になり、プロジェクト固有ホストをDNS解決できなくなっていた。プロジェクトを復元し、`ACTIVE_HEALTHY` とDNS応答を確認。
- **エラー表示**: DBクエリ時の例外チェーンから `socket.gaierror` を検出し、「Supabaseプロジェクトが停止している可能性があります」と案内する接続エラーへ変換。無関係な例外は従来の汎用表示を維持。
- **検証**: `scripts/check.py` の依存整合性、compileall、Ruff format/lint、pytest（41件）は全成功。`scripts/live_smoke.py` でログイン、セッション、カード、原文、復習進捗、日次割当、削除を確認し、StreamlitのローカルHTTP 200も確認。

### 開発環境・検証基盤のPython 3.12統一（2026-06-24）
- **依存再現性**: 検証済み直接依存を `constraints.txt` に固定し、ローカル・CI・devcontainerのインストールを同じ制約付きコマンドへ統一。
- **実行環境**: 文書とdevcontainerをPython 3.12へ揃え、参照されていないgit管理外の旧 `venv/`（Python 3.13.9）を削除して `.venv`（Python 3.12.10）へ一本化。
- **Windows/Codex安定性**: pytestとRuffのtemp/cacheを `.states/` 配下へ固定し、検証スクリプトへ依存整合性確認とcompileallを追加。
- **基準線**: 既存format checkで不合格だった4ファイルをRuffで機械整形し、挙動変更なしでCI基準線を正常化。
- **検証**: 現行 `.venv` とconstraintsから新規作成した使い捨てPython 3.12環境の両方で、pip check、compileall、Ruff format/lint、pytest（38件）に成功。Streamlit headless起動もHTTP 200を確認。

### カード管理画面の並び順改善（2026-06-18）
- **UI**: カード管理画面の検索/タイプ絞り込み行に「並び順」を追加し、初期値を「50音順」にした。選択肢は「50音順」「お気に入り優先」「重要度順」「復習日が近い順」。
- **仕様**: DB変更なしで、タイトル優先・未設定時は原文/問題文を使う表示名キーを NFKC 正規化、カタカナ→ひらがな化、空白整理して並べる。漢字タイトルは読み仮名ではなく表示文字順。
- **整理**: 原文カードと原文なし暗記カードの両方に同じ並び順を適用し、タイプ絞り込みも孤立カードへ適用。紐づきカードは `source_id` ごとの辞書で共有するようにした。
- **検証**: `ruff format --check pages\manage_page.py tests\test_manage_page_sorting.py`, `ruff check pages\manage_page.py tests\test_manage_page_sorting.py`, `pytest tests\test_manage_page_sorting.py -q`, `pytest tests -p no:cacheprovider -q` は成功。

### カード管理画面の共通タイトル編集対応（2026-05-30）
- **UI**: カード管理画面の原文カード編集に「タイトル」欄を追加。保存時は原文カードと紐づく暗記カードへ同じ共通タイトルを反映し、再生成上書きでも編集後タイトルを使う。
- **孤立カード**: 原文なし暗記カードでもタイトルを編集でき、タイトル検索にも対応。
- **検証**: `ruff format --check pages\manage_page.py`, `ruff check pages\manage_page.py`, `pytest tests -p no:cacheprovider -q` は成功。`scripts/check.py` は lint/test は成功したが、未編集の `pages\add_card_page.py`, `pages\review_page.py`, `services\card_service.py`, `tests\test_logic.py` の既存format差分で format check のみ失敗。

### 知識・類型カードの【】ハイライト指定化（2026-05-30）
- **仕様変更**: 知識・類型カードのハイライト指定を、別入力の「ハイライト語」から本文内の `【】` 指定へ変更。復習・プレビュー表示では `【】` を出さず、囲まれた箇所だけを赤下線で表示する。
- **互換性**: DBスキーマは変更せず、`highlighted_keywords` は新規カードでは `【】` から抽出して保存。本文に `【】` がない旧方式カードは既存の `highlighted_keywords` フォールバックで表示を維持する。
- **UI**: カード追加画面とカード管理画面の知識・類型フローから「ハイライト語」欄を外し、本文欄で `【】` を直接編集する方式に統一。孤立カード編集も同じ保存ルールに合わせた。
- **検証**: `ruff check services\card_service.py pages\add_card_page.py pages\manage_page.py pages\review_page.py tests\test_logic.py`, `pytest tests\test_logic.py -q`, `pytest tests -q` は成功。`streamlit run app.py --server.port 8501 --server.headless true` を起動し、`curl -I http://localhost:8501` でHTTP 200を確認。

### プロダクト改善ロードマップ実装（2026-05-28）
- **データ保全**: JSONバックアップをv2スキーマ化し、`source_cards` の `export_id` と `cards.source_export_id` の対応表で復元時の `source_id` を張り直すように変更。`rank`, `card_type`, `highlighted_keywords`, SM-2進捗, `blank_count`, `is_favorite` も維持する。
- **書き込み整合性**: `use_cases/card_workflows.py` を追加し、カード作成・再生成・インポートの複数DB書き込みを集約。作成途中で失敗した場合は作成済みカード/原文を削除し、再生成では新カード作成成功後に旧カードを削除する。
- **日次ノルマ永続化**: `migration_daily_assignments.sql` と `storage.py` の `daily_assignments` CRUDを追加。適用済みDBでは当日割当と完了状態を保存し、未適用DBでは従来のセッション状態へフォールバックする。
- **スケール/運用品質**: `storage.py` のカード/原文読み込みをページング化し、CI workflow と読み取り専用の `scripts/check.py` に更新。アプリ基準日は `services/time_service.py` で日本時間に統一。
- **検証**: `ruff format --check .`, `ruff check .`, `pytest tests -p no:cacheprovider -q` は25件成功、`compileall`, `python scripts/check.py` も成功。`streamlit run app.py --server.port 8501 --server.headless true` はHTTP 200応答、`python app.py` の直接実行もStreamlit bare mode警告のみで終了。in-app browser確認はCodex側sandboxで接続できず未実施。
- **ライブ確認**: Supabase MCPで `daily_assignments`, `daily_assignments_data_api_grants`, `daily_assignment_index_and_policy_cleanup` を適用。Security Advisorは警告0件。Performance Advisorは未使用インデックスINFOのみ。`scripts/live_smoke.py` でログイン相当、セッション作成/削除、一時カード追加、復習進捗更新、日次割当保存/完了、削除と残骸0件を確認。

### Supabase Data API明示GRANT対応（2026-05-28）
- **背景**: SupabaseのData API仕様変更により、`public` schemaの新規テーブルはPostgREST / GraphQL / Supabase clientから使う前に明示GRANTが必要になる。
- **方針**: 現行どおりStreamlitサーバー側でSupabaseキーを秘匿する運用を前提に、`anon` / `authenticated` ではなく `service_role` のみに既存4テーブルのData API権限を明示する。
- **修正**: `migration_data_api_grants.sql` を追加し、将来オブジェクトの自動公開default privilegesを取り消し、`users`, `sessions`, `cards`, `source_cards` への `service_role` CRUD権限を明示。`migration_rls.sql`, `DEVELOPMENT.md`, `OPERATOR_ACTIONS.md` にRLSとGRANTの役割分担、Security Advisor確認、SQL実行後の確認観点を追記。
- **本番適用**: Supabase project `zozsikyinpasapuxjbtg` に `data_api_explicit_grants` と `tighten_postgres_public_default_privileges` を適用。4テーブルの `anon` / `authenticated` 権限は消え、`service_role` はCRUDのみになった。Security Advisorは `lints: []`。
- **本番検証**: 一時データ `codex-grant-smoke-20260528` でログイン相当、原文追加、カード追加、復習更新、読込、削除を確認。件数は `users=4`, `sessions=102`, `source_cards=122`, `cards=189` に戻った。
- **残件**: `supabase_admin` 所有のdefault privilegesはMCPの `postgres` 権限では変更できないため、新規テーブルをDashboard UI等で作る場合も必ず同じ変更内で明示GRANTを確認する。

### 本日のノルマ初回1枚化バグ修正とアプリ本体点検（2026-05-20）
- **不具合**: アプリ起動直後、本日のノルマが20枚あるユーザーでも特定カード1枚だけが表示され、その1枚を消化すると正規の20枚分が現れる状態になっていた。
- **原因**: `select_hybrid_quota()` の穴埋め数調整で、同じ高blankカードが同一選定結果に何度も再投入され、20件の候補が同一ID20件になっていた。その後 `reconcile_daily_quota()` が重複IDを1件に畳むため、初回だけ1枚表示になっていた。
- **修正**: `_adjust_to_target_blanks()` をカードID一意性前提に直し、入れ替えごとに未選定候補を再計算し、戻り値直前にも一意IDで不足分を補充するように変更。回帰テストを追加し、アプリ本体の整形、型注釈、検証スクリプトの `shell=True` 排除も実施。
- **検証**: `pytest tests -p no:cacheprovider -q` は18件成功。`ruff check .`、`ruff format --check .`、`compileall` も成功。ライブDBのノルマ20ユーザーで due 178件から初回割当20件・一意20件を確認。

### ノルマカード選定の重複ID補正（2026-05-15）
- **不具合**: 本日のノルマ上限が20枚でも、セッション内の `quota_card_ids` に同一カードIDが重複して入ると、表示上は「0 / 20」なのに残りが1枚になる。
- **原因**: ノルマ選定結果のIDリストを正規化せず、表示時に `set` 化した結果、重複IDが1枚分に潰れていた。
- **修正**: `reconcile_daily_quota()` を追加し、重複ID・削除済みID・ノルマ変更後の既レビュー済みカードを補正してから、不足分だけdueカードで補充するように変更。重複候補が選定結果に混入しない回帰テストも追加。

### ログイン・カード生成機能のシンプル化＆管理画面の利便性向上（2026-05-13）
- **ログイン画面**: パスワード機能を廃止。登録ユーザー一覧からのワンクリックログインに変更。
- **カード生成（AI廃止）**: 自動文節分割・穴埋め提案を廃止。手動（【】指定）による作成フローに一本化し操作を簡略化。
- **管理画面の保存ボタン制御**: 変更がない場合は「保存」ボタンを非活性化。保存時には「原文、カード1の問題」など変更箇所を詳細にフィードバック。
- **カード再生成（上書き）**: 管理画面上で原文を編集し、「カードを再生成」してプレビュー表示・一括上書きするフローを追加。

### カード生成アルゴリズム全面修正 & UI二重rerunの完全排除（2026-05-01）
- **カード生成アルゴリズム全面修正（正しい仕様に準拠）**: 旧ロジックではユーザーが指定した穴埋め箇所が5個未満の場合に、アルゴリズム側で勝手に非選択文節をフィラーとして追加選定していた。これは仕様に反するため、フィラー追加ロジック（`_get_filler_groups`, `_get_adjacent_indices`）を全面削除。正しい仕様: ①穴埋め箇所5個以下→指定箇所のみで1枚生成 ②穴埋め箇所6個以上→ceil(N/5)枚のカードを生成し、各カードにユーザー指定の穴埋め箇所から5箇所ずつ割り当て（最後のカードが5箇所未満の場合は他カードの穴埋め箇所から重複補充）。また `build_card_from_groups` を `idx_to_group` マッピング方式に改修し、隣接グループが正しく独立した穴埋めとして描画されるようにした。

- **UI二重rerun排除**: `pages/add_card_page.py`にて、「AIに提案させる」ボタンおよび文節のトグルボタンで意図せず発生していた不要な`st.rerun()`を削除。とくにトグルボタンは状態更新を`on_click`コールバック（`_toggle_phrase`）に移行し、スクリプト実行前に状態を反映させることで、UIの「謎の画面更新（チラつき・二重リロード）」を完全に排除。

### カード生成ロジック修正 & ページ更新バグ修正（2026-04-28）
- **穴埋め5箇所保証**: `generate_cards_from_selection` で穴埋め箇所が5未満の場合、非選択の実質的文節からランダムにフィラーを追加して必ず5箇所にする。フィラー同士・既存穴埋めとの隣接を回避する逐次選択方式を実装
- **謎のページ更新修正**: 
  - `CookieController` を `st.session_state` にシングルトン化し、毎rerunでの再インスタンス化による予期しないrerunを防止
  - `add_card_page.py` のテキスト入力ウィジェットで `value=` + `key=` の二重指定パターンを排除。`key` によるsession_stateの自動管理 + `on_change` コールバック方式に統一
  - `sidebar.py` のログアウト処理でも `CookieController` のシングルトンを再利用し、クッキー削除後に `time.sleep(0.5)` で反映を待機


### ノルマ数変更バグ修正（2026-04-27）
- **不具合**: ノルマ数を変更すると既達成分がリセットされ残ノルマが不正になる
- **原因**: `quota_card_ids`をNullリセット→再選択時に既レビュー済みカードを考慮していなかった
- **修正**: ノルマ変更時は既レビュー済みカードを維持し、不足分のみ新規選択する方式に変更。進捗表示も`quota_card_ids ∩ reviewed_card_ids`で正確に算出するように修正

### UI改善および出題メカニズム改修（2026-04-19）
- **UI修正**: Streamlitのネイティブサイドバー用メニュー（ページ選択）をCSSで完全に非表示化
- **復習ロジック改善**: 科目（カテゴリ）間の偏りをなくすため、1日の出題カードを各科目から均等に選定する「ラウンドロビン方式」を導入。暗記カードが0枚の科目も安全にスキップする仕様に修正

### コードベース総合改善（2026-04-13）
- **app.py 分割**: 2595行 → ~100行。pages/ + services/ の3層アーキテクチャに
- **CSS外部化**: styles/ ディレクトリに base.css / dark_mode.css / mobile.css
- **サービス層**: ai_service.py（Geminiシングルトン）、review_service.py（SM-2）、card_service.py（カード生成）
- **品質改善**: Type Hints全面導入、エラーハンドリング共通化（QuotaExceededError）
- **バグ修正**: 円グラフ色分け、統計重複排除、N+1クエリ修正
- **パフォーマンス**: setベース比較（O(n²)→O(n)）
- **テスト**: tests/ ディレクトリ化、6件全パス
- **検証**: ruff All checks passed

## 今後の課題
- [ ] APIキー暗号化（Fernet対称暗号）
- [ ] auth.py / storage.py のType Hints追加
- [ ] DB操作・エクスポートの統合テスト追加
- [ ] Streamlit実機での全タブ動作確認

## 2026-12-15 Codex運用

AGENTS.mdにWeb版とPython版の検証経路を明記。共通データの変更時は両方を確認する。
