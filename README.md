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
