# ai-sandbox

WSL 2 上の Ubuntu で、ホストのホームや SSH 鍵を直接共有せずに Codex CLI を使うための開発環境です。Rootless Podman でコンテナを動かし、作業対象のコードは専用のボリュームに保存します。ホストとの資料や成果物の受け渡しには `exchange/` を使います。

## 利用前に確認すること

- 手順書は Ubuntu 24.04 を想定しています。Ubuntu にパッケージを導入できる権限と、Codex にログインできるアカウントが必要です。
- 公開リポジトリだけを扱う場合も、初回起動には GitHub トークンを Podman Secret に登録する必要があります。対象リポジトリ、権限、有効期限を限定してください。
- **コンテナから外部に通信できます。** コンテナ内のプログラムは GitHub トークンや Codex の認証情報を読めます。信頼できるコードだけを実行し、共有フォルダーに秘密情報を置かないでください。

旧版を使用中の場合は別のディレクトリに取得してください。以前のコード、設定、認証情報は自動で移行されません。同じ Podman ユーザーで同名のコンテナやボリュームがある場合、取得先を変えても再利用されます。

## 始め方

WSL の Ubuntu で Git を使って取得します。取得済みの場合は、そのディレクトリで手順書を開いてください。

```sh
mkdir -p ~/work && cd ~/work &&
git clone https://github.com/kame-lab/ai-sandbox.git &&
cd ai-sandbox
```

`explorer.exe docs` を実行し、[ai-sandbox-setup-guide.html](docs/ai-sandbox-setup-guide.html) をダブルクリックします。手順書はブラウザーだけで読めます。

## 手順書の読み方

| やりたいこと | 開く章 |
| --- | --- |
| 初めて環境を構築し、Codex に依頼する | [第1章から第6章](docs/ai-sandbox-setup-guide.html#overview)（第3章の取得は省略） |
| 作業を再開する、資料を渡す、停止する | [第7章 日常の使い方](docs/ai-sandbox-setup-guide.html#daily) |
| イメージや GitHub トークンを更新する | [第8章 更新とメンテナンス](docs/ai-sandbox-setup-guide.html#maintenance) |
| 起動や認証の問題を解決する | [第9章 困ったとき](docs/ai-sandbox-setup-guide.html#troubleshoot) |
