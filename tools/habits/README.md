# 学習通知の導入と停止

この手順は環境ごとに行う。ローカル検証だけではメールやプッシュは届かない。検証環境には許可済みの試験用アカウントだけを登録する。送信は初期状態で停止する。既存の無料枠の残りを確認できない場合は定時実行を開始しない。

## 準備

1. 既存のバックアップを隔離環境に復元し、適用済みSQLを内容でも確認する。重要度別の割当まで適用した後に、追加分の `supabase/migrations/20261221010000_habits.sql` を適用する。既存の学習履歴を保持する。DBの更新をWeb配信より先に行う。
2. Supabaseの管理者として同じ環境の tools/habits/vault.sql を適用し、Vaultの habit_function_url にその環境の通知関数のHTTPS URLを登録する。プッシュの起動には90秒で失効する使い捨ての値を用いる。常設の秘密鍵を定時ジョブや送信待ちデータに含めない。
3. habit-reminders を main.ts から配信する。この関数だけJWT検証を無効にし、独自のヘッダー認証で鍵なしと不正な鍵のPOSTが403となることを確認する。管理者が select study_private.invoke_push(true) を実行して初期化する。鍵ペアは関数内で生成しVaultの habit_vapid に保存する。Webの VITE_WEB_PUSH_PUBLIC_KEY には publicKey だけを渡す。
4. 無料プランの範囲内で schedule.sql を適用する。毎日日本時間0時5分に未訪問日を集計し、5分ごとに登録端末と設定時刻を判定する。Vault方式では定時ジョブがプッシュの送信スイッチになる。停止する場合は habit-reminders-minute だけを解除して habit-day-snapshot は維持する。
5. 専用Gmailで非公開のApps Scriptを作成する。`Setup.gs` の3つの REPLACE_WITH 項目に送信元アドレス、通知関数のHTTPS URL、末尾のスラッシュを除いたアプリのHTTPSオリジンを入れ、`Reminder.gs` と一緒に保存する。送信担当者以外には編集権限を与えない。
6. `prepareReminders` を実行し、Googleの権限を確認する。スクリプトプロパティに自動生成される MAIL_SECRET は表示・転記しない。実行ログの照合用IDのみを同じ環境の HABIT_MAIL_DIGEST に設定する。環境変数を登録できない場合は、配信用の main.ts の mailDigest にだけ照合用IDを指定する。実行時の Deno.env.set は使えない。再配信時も同じ設定を維持する。
7. `enableReminders` が認証と接続を確認してから5分間隔のトリガーを登録する。照合用ID方式では SEND が enabled のときに配信する。Webの VITE_HABIT_EMAIL を enabled にしてビルドし、既存のプッシュ公開鍵も維持する。通知は利用者ごとの登録制でメールの初期時刻は日本時間8時。

## 送信確認と復旧

- 未送信の検証は `web/test/reminders.test.ts`、`web/test/database.test.ts`、`supabase/functions/habit-reminders/index_test.ts` で行う。旧方式の HABIT_MAIL_SECRET を使う場合は関数の HABIT_SEND も必要。
- 試験用の利用者が設定で時刻と受信有無を保存する。メールの宛先は招待済みのログインアドレス。プッシュは端末ごとに登録する。iPhoneではホーム画面から起動する。通常版を先に完了した場合の停止、メール送信元と返信先、通知からの再開、端末解除を確認する。通知には最大30分の送信期限がある。時刻を過ぎて有効にすると期限内は送られる場合がある。
- 結果不明または送信中のままの通知は自動再送しない。受理と実際の受信は区別する。失効端末は再登録する。設定変更や通知の状態を、宛先・購読URL・教材内容・鍵を出力せず確認する。
- メール停止時はスクリプトの SEND を無効にする。照合用IDの設定を外せば関数側でも停止できる。定時処理自体を止める場合はApps Scriptトリガーを無効にし、対象環境で `select cron.unschedule('habit-reminders-minute')` を実行する。停止中の未訪問日には集計漏れが生じ得る。DBの新しい記録は残し、旧Web版へ戻す場合も進行中の割当を確認する。
- 通知の設定と端末購読は完全バックアップの対象外。復元先では再設定する。無料枠は他の処理と共用するため、実行量を確認し、超過前に止める。
