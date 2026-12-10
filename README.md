# Dev Port Checker

Read-only Windows utility that lists local development-server candidates. It does not start, stop, or kill processes, does not change the PowerShell execution policy, and does not use the network. It switches the console code page to UTF-8 for that run and restores the previous value after a keypress, when the previous value was saved.

個人開発でローカル開発サーバーを止め忘れるのを防ぐため、いま待受中の開発サーバー候補をその場で表示する軽量ツールです。

## 使い方

[check-dev-servers.bat](check-dev-servers.bat) をダブルクリックします。確認が終わったら、何かキーを押すとウィンドウが閉じます。

ショートカットから実行する場合も、リンク先はこの BAT ファイルにします。作業フォルダーが別の場所でも動きます。管理者として実行する必要はありません。

コマンドプロンプトから実行する場合:

```bat
check-dev-servers.bat
```

終了コードは次のとおりです。

- `0` — 確認が完了した。候補 0 件も、取得に成功したうえでの 0 件である。
- `1` — 確認を完了できなかった。件数は不明であり、0 件ではない。
- `2` — TCP の取得はできたが、一部のプロセス名を取得できなかった。

## 表示するもの

待ち受けアドレス、ポート、プロセス名、PID です。

同一アドレス・同一ポート・同一 PID の重複行は 1 行にまとめます。同一 PID と同一ポートでも、IPv4 と IPv6 は別の待ち受けとしてそれぞれ 1 件です。表示件数はこの行数です。

## 0 件と失敗の違い

次の文言のときだけ、候補が本当に 0 件です。

`稼働中の開発サーバー候補は見つかりませんでした。`

次の場合は 0 件とは表示しません。

- TCP の待ち受け一覧を取得できなかった
- スクリプト本体を読めなかった
- 予期しないエラーが起きた
- 名前を取得できなかった待ち受けが残っている

名前を取得できた候補がある場合は、その一覧を出したうえで、未確認のプロセス数と待ち受け行数を別に表示します。

## 検出対象

TCP の `Listen` のうち、次の実行ファイル名と一致するものだけです。大文字と小文字は区別しません。

`node`、`python`、`pythonw`、`py`、`java`、`javaw`、`ruby`、`php`、`php-cgi`、`perl`、`deno`、`bun`、`dotnet`、`erl`、`beam.smp`

PID が 4 以下のプロセスと、ポート番号が 1 未満の待ち受けは対象外です。

## 制約

- UDP や、こちらから張った接続は見ません。
- 実行ファイル名だけで判断します。Vite も言語サーバーも、待受中なら `node` として出ます。役割は区別しません。
- コマンドラインは表示しません。
- 自前の名前でビルドした Go や Rust の実行ファイルは出ません。
- WSL や Docker の内側にあるサーバーは、Windows 側の実行ファイル名が許可リストと違うことが多く、出ません。
- 実行時点の一覧です。監視や常駐はしません。
- TCP 一覧の取得とプロセス名の取得は連続して行います。その間に終了したプロセスは、候補 0 件ではなく未確認として扱います。
- 取得コマンドがエラーなく一部の待ち受けだけを返した場合、欠けていることは検知できません。
- コードページは、起動前の値を数値として保存できたときだけ、キー入力のあと元に戻します。保存できなかった場合は 65001 のままにして、その旨を表示します。
- Windows 10 / 11 の Windows PowerShell 5.1 を想定しています。`Get-NetTCPConnection` は環境によって数秒かかることがあります。

## 安全性

このツールが行うのは、自マシンの TCP LISTEN の参照と、プロセスのイメージ名の参照だけです。

行わないことは次のとおりです。

- プロセスの起動、停止、強制終了
- 実行ポリシーの変更、`-ExecutionPolicy` の指定、権限昇格
- 外部通信、常駐、ログファイルの作成
- コマンドライン、環境変数、ファイルパスの表示

## ライセンス

[MIT License](LICENSE)
