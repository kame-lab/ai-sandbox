# ai-sandbox

WSL 2 上の Ubuntu で、ホストのホームや SSH 鍵を直接共有せずに Codex CLI を使うための開発環境です。Rootless Podman でコンテナを動かし、作業対象のコードは専用のボリュームに保存します。ホストとの資料や成果物の受け渡しには `exchange/` を使います。

## 利用前に確認すること

- 手順書は Ubuntu 24.04 を想定しています。Ubuntu にパッケージを導入できる権限と、Codex にログインできるアカウントが必要です。
- 公開リポジトリだけを扱う場合も、初回起動には GitHub トークンを Podman Secret に登録する必要があります。対象リポジトリ、権限、有効期限を限定してください。
- **コンテナから外部に通信できます。** コンテナ内のプログラムは GitHub トークンや Codex の認証情報を読めます。信頼できるコードだけを実行し、共有フォルダーに秘密情報を置かないでください。

旧版を使用中の場合は別のディレクトリに取得してください。以前のコード、設定、認証情報は自動で移行されません。同じ Podman ユーザーで同名のコンテナやボリュームがある場合、取得先を変えても再利用されます。

## 構築・運用手順書

初めて使う方は、[構築・運用手順書](docs/ai-sandbox-setup-guide.md)を第1章から順に進めてください。ai-sandbox の取得方法は[第3章](docs/ai-sandbox-setup-guide.md#project-dir)で説明します。

| やりたいこと | 開く章 |
| --- | --- |
| 初めて環境を構築し、Codex に依頼する | [第1章から第6章](docs/ai-sandbox-setup-guide.md#overview) |
| 作業を再開する、資料を渡す、停止する | [第7章 日常の使い方](docs/ai-sandbox-setup-guide.md#daily) |
| イメージや GitHub トークンを更新する | [第8章 更新とメンテナンス](docs/ai-sandbox-setup-guide.md#maintenance) |
| 起動や認証の問題を解決する | [第9章 困ったとき](docs/ai-sandbox-setup-guide.md#troubleshoot) |

## コミット時にディレクトリの容量を確認する

コンテナ内でコミットすると、Git の `pre-commit` フックが設定ファイルに書いたディレクトリの使用量を調べます。上限を超えると端末に警告を表示します。容量超過や計測・通知の失敗でコミットは止まりません。リポジトリ独自のフックも引き続き動きます。

端末の警告には、AI に利用者への報告と、ディスクを多く使う作業を続ける前の調査を促すメッセージが付きます。利用者の許可なくファイルを削除しないようにも伝えます。このメッセージは ntfy には送りません。

### リポジトリごとに有効にする

新しいイメージにはフックを登録済みです。旧版を使っている場合は、作業を保存して[イメージを更新](docs/ai-sandbox-setup-guide.md#maintenance)してください。

コンテナ内で対象のリポジトリに移動し、初回だけ[設定例](config/disk-check.conf.example)をコピーします。Tsumiki の場合は次の手順で設定できます。

```sh
cd /workspace/tsumiki
conf="$(git rev-parse --git-common-dir)/disk-check.conf"
cp -n /usr/local/share/ai-sandbox/disk-check.conf.example "$conf"
nvim "$conf"
```

- 通常の保存先は `.git/disk-check.conf` です。同じリポジトリのワークツリー間で共有します。ファイルを改名するか空にすると監視を停止できます。
- 1行に絶対パスと正の数の上限を空白で区切って書きます。パスに空白は使えません。例えば `/tmp 5` は 5 GB（1 GB = 1024³ バイト）を超えると警告します。行を追加・編集すると次のコミットから反映されます。空行、`#` で始まる行、存在しないディレクトリは無視します。
- ホストの `exchange/outbox` はコンテナ内の `/exchange/outbox` です。設定例ではホームの `.cargo` に 3 GB の上限を設けています。現在の Cargo の保存先 `/opt/cargo` は監視対象に含まれません。
- コミット時だけ `du` を実行します。ファイル数が多いと計測に時間がかかります。`git commit --no-verify` でフックを省略すると確認できません。

### ntfy でも警告を受け取る

コンテナ内で個人用の設定ファイルを作ります。URL を設定しなければ警告は端末だけに表示されます。

```sh
mkdir -p ~/.config/ai-sandbox
touch ~/.config/ai-sandbox/notify.env
chmod 600 ~/.config/ai-sandbox/notify.env
nvim ~/.config/ai-sandbox/notify.env
```

ファイルに `NTFY_URL=https://ntfy.sh/自分のトピック名` の形式で1行書きます。引用符は不要です。上限を超えた項目をまとめて、プロジェクト名、絶対パス、使用量、上限を1回で送ります。送信は最長3秒で打ち切ります。URL はコンテナ内のプログラムから読めるため、共有フォルダーやリポジトリにコピーしないでください。
