# krazo-tomcat-demo

Jakarta MVCの実装であるEclipse Krazo 4.1（プレビュー版）を、Apache Tomcat 12で動かす最小構成のサンプルです。ビルドからデプロイ、動作確認までをスクリプト1本で行えます。

設計の背景、判断の理由、既知の制約は[設計ドキュメント](docs/design.md)にまとめています。

## 必要なもの

- JDK 21以上
- Maven 3.9以上
- `curl`と`unzip`

Tomcatのインストールは不要です。ビルド時にTomcat 12のスナップショットを取得し、`target/tomcat`に展開します。

## 動かす

```bash
./verify.sh          # ビルド、起動、13項目の確認、停止まで行う
./verify.sh --keep   # 確認後もTomcatを起動したままにする（Ctrl+Cで停止）
```

初回はKrazo、Tomcat、Mavenプラグインをダウンロードするため、しばらく表示が止まったように見えます。成功すると、最後に`Result: 13 passed, 0 failed`と表示されます。

`--keep`で起動したあとは、ブラウザで次の画面を開けます。

| URL                                                   | 内容                                   |
| ----------------------------------------------------- | -------------------------------------- |
| http://localhost:18080/krazo-demo/mvc/hello?name=Duke | あいさつと、動作中のTomcatのバージョン |
| http://localhost:18080/krazo-demo/mvc/tasks           | タスクの一覧と追加                     |

ポート18080が使用中の場合は、別のポートを指定します。

```bash
PORT=18081 ./verify.sh --keep
```

## うまくいかないとき

| 表示                   | 対処                                                                                                 |
| ---------------------- | ---------------------------------------------------------------------------------------------------- |
| `JDK 21+ is required`  | `java -version`を確認し、JDK 21以上に切り替える                                                      |
| `Port 18080 is in use` | `PORT`で別のポートを指定する                                                                         |
| `Build failed`         | 直前のMavenのエラーを確認する。社内ネットワークなどでは、下記3つのリポジトリに接続できるかも確認する |
| `FAIL`の行がある       | `target/verify/`にある応答のHTMLと`tomcat.log`を確認する                                             |

接続先のリポジトリは、`repo.maven.apache.org`、`central.sonatype.com`、`repository.apache.org`です。

## 構成

```
pom.xml                     依存関係と、Tomcat 12の取得
verify.sh                   ビルド、デプロイ、HTTPでの動作確認
src/main/java/com/example/krazo/
  MvcApplication.java       ベースパス（/mvc）とCSRFの設定
  HelloController.java      受付コントローラ
  TaskController.java       タスクの一覧と追加
  TaskForm.java             入力値と検証ルール
  TaskStore.java            タスクの保管（メモリ上）
  FlashMessage.java         リダイレクト後に1回だけ表示するメッセージ
src/main/webapp/WEB-INF/
  beans.xml                 CDIの設定
  views/                    JSP
docs/design.md              設計ドキュメント
```

## 注意

Krazo 4.1とTomcat 12はどちらも開発中のスナップショットです。取得する日によって中身が変わるため、同じ手順でも結果が変わることがあります。本番環境では使わないでください。

## 参考

- [Eclipse Krazo ダウンロードページ（Apache Tomcat）](https://eclipse-ee4j.github.io/krazo/downloads/#apache-tomcat)
- [Eclipse Krazo ドキュメントのTomcatの章](https://github.com/eclipse-ee4j/krazo/blob/main/documentation/src/main/asciidoc/_tomcat.adoc)
