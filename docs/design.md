# 設計ドキュメント: krazo-tomcat-demo

## 1. 目的と範囲

Eclipse Krazo 4.1で追加された`krazo-tomcat`を使い、Jakarta MVCのアプリケーションがApache Tomcat 12で動くことを確かめる。あわせて、Tomcatで必要になる最小限の構成を示す。

**対象とすること**

- コントローラーからJSPを表示する基本の流れ
- フォーム送信に必要な機能（入力検証、CSRF対策、リダイレクト後のメッセージ表示）
- 上記をHTTP経由で確かめる自動チェック

**対象としないこと**

- データの永続化、認証、多言語対応
- JSONを返すREST API（`krazo-tomcat`はJSONプロバイダーを含まない）
- JSP以外のビューエンジン
- 性能の測定

## 2. 全体構成

Tomcatはサーブレットコンテナであり、Jakarta REST、CDI、Jakarta Validationを持たない。不足する実装は`krazo-tomcat`がまとめて持ち込み、WARの`WEB-INF/lib`に入る。

```mermaid
flowchart TB
    Browser[ブラウザ]
    subgraph Tomcat["Apache Tomcat 12（Servlet、JSP、EL）"]
        subgraph WAR["krazo-demo.war"]
            App["アプリケーション<br>コントローラー、フォーム、JSP"]
            Krazo["Eclipse Krazo<br>Jakarta MVC"]
            Libs["Jersey（Jakarta REST）<br>Weld（CDI）<br>Hibernate Validator<br>JSTL"]
        end
    end
    Browser -->|HTTP| Tomcat
    App --> Krazo --> Libs
```

| 仕様               | 提供元                                | 確認したバージョン |
| ------------------ | ------------------------------------- | ------------------ |
| Servlet、JSP、EL   | Tomcat                                | 12.0.0-M1-dev      |
| Jakarta MVC        | Krazo（`krazo-core`、`krazo-jersey`） | 4.1.0-SNAPSHOT     |
| Jakarta REST       | Jersey                                | 5.0.0-M1           |
| CDI                | Weld（`weld-servlet-shaded`）         | 7.0.1.Final        |
| Jakarta Validation | Hibernate Validator                   | 9.2.0.Final        |
| JSTL               | GlassFish JSTL                        | 3.0.1              |

`pom.xml`に直接書く依存関係は、`krazo-tomcat`と、`provided`スコープのServlet APIの2つだけである。

### 起動の流れ

`web.xml`は置かない。Weld、Krazo、Jerseyは、それぞれが持つ`ServletContainerInitializer`を通じてTomcatから起動される。アプリケーション側の設定は、`beans.xml`と`MvcApplication`だけで済む。

## 3. 画面とURL

コンテキストパスは`/krazo-demo`、MVCのベースパスは`/mvc`。

| メソッドとパス                        | 処理                       | 応答                                     |
| ------------------------------------- | -------------------------- | ---------------------------------------- |
| `GET /mvc/hello?name=`                | `HelloController#hello`    | 200 `hello.jsp`（`name`省略時は`Krazo`） |
| `GET /mvc/tasks`                      | `TaskController#list`      | 200 `tasks.jsp`                          |
| `POST /mvc/tasks`（成功）             | `TaskController#create`    | 303 `/mvc/tasks`へリダイレクト           |
| `POST /mvc/tasks`（入力エラー）       | `TaskController#create`    | 400 `tasks.jsp`にエラーを表示            |
| `POST /mvc/tasks`（CSRFトークンなし） | コントローラーは呼ばれない | 403 Tomcat標準のエラー画面               |

`title`の検証ルールは、必須（空白のみも不可）かつ20文字以内。

## 4. コンポーネント

| クラス            | スコープ             | 役割                                             |
| ----------------- | -------------------- | ------------------------------------------------ |
| `MvcApplication`  | -                    | ベースパスとCSRF保護の方式を決める               |
| `HelloController` | 指定なし             | 名前とサーバー情報を`Models`に入れてビューを返す |
| `TaskController`  | `@RequestScoped`     | 一覧の表示、登録、入力エラーの処理               |
| `TaskForm`        | -                    | フォームの入力値と検証ルール                     |
| `TaskStore`       | `@ApplicationScoped` | タスク名をメモリ上のリストで保管する             |
| `FlashMessage`    | `@RedirectScoped`    | リダイレクト後に1回だけ表示するメッセージ        |

## 5. タスク登録の流れ

```mermaid
sequenceDiagram
    participant B as ブラウザ
    participant K as Krazo / Jersey
    participant C as TaskController
    participant S as TaskStore
    B->>K: POST /mvc/tasks（_csrf, title）
    alt CSRFトークンがない
        K-->>B: 403
    else トークンが正しい
        K->>K: titleを検証し、結果をBindingResultに入れる
        K->>C: create(form)
        alt 入力エラーあり
            C-->>B: 400 tasks.jsp（エラーを表示）
        else 入力エラーなし
            C->>S: add(title)
            C->>C: FlashMessageに文言を設定
            C-->>B: 303 Location: /mvc/tasks?...ScopeId=...
            B->>K: GET /mvc/tasks?...ScopeId=...
            K->>C: list()
            C-->>B: 200 tasks.jsp（メッセージと一覧）
            Note over K: 表示後にFlashMessageを破棄
        end
    end
```

`@RedirectScoped`の値はHTTPセッションに保存され、リダイレクト先のURLに付くIDで引き当てられる。ビューの処理が終わると破棄されるため、次の表示ではメッセージは出ない。

## 6. 設計上の判断

| 判断                                             | 理由                                                                 | 受け入れた点                                             |
| ------------------------------------------------ | -------------------------------------------------------------------- | -------------------------------------------------------- |
| 個別のライブラリではなく`krazo-tomcat`に依存する | Krazoが試験した組み合わせをそのまま使える                            | ライブラリの版はKrazo側の更新に従う                      |
| `bean-discovery-mode`を`all`にする               | 公式手順の指定。スコープ注釈のないコントローラーもCDIの対象になる    | 対象クラスが増えると、起動時の走査も増える               |
| ベースパスを空にせず`/mvc`にする                 | 空にすると、静的ファイルや他のサーブレットと衝突しうる               | URLが1階層深くなる                                       |
| CSRF保護を`IMPLICIT`にする                       | 既定の`EXPLICIT`では、`@CsrfProtected`を付け忘れたPOSTが無防備になる | すべてのフォームにトークンの埋め込みが必要               |
| 入力項目に`@MvcBinding`を付ける                  | エラーを`BindingResult`で受け取り、同じ画面に表示できる              | 付け忘れると、コントローラーが呼ばれずにエラー応答になる |
| 登録成功後はリダイレクトする                     | 再読み込みによる二重登録を防ぐ                                       | メッセージの受け渡しに`@RedirectScoped`が必要            |
| Tomcatを`target/`に展開する                      | インストール済みのTomcatに影響せず、誰の環境でも同じ手順になる       | 初回のダウンロードに時間がかかる                         |
| JUnitではなくシェルスクリプトで確認する          | 実際のTomcatにHTTPで確認でき、テスト用の依存関係も増えない           | `mvn test`では実行されない                               |

## 7. セキュリティ

- **XSS:** 利用者の入力は、`hello.jsp`では`mvc.encoders.html()`、`tasks.jsp`では`<c:out>`でエスケープする。JSPのELは自動でエスケープしないため、新しい項目を表示するときも必ずどちらかを使う。
- **CSRF:** トークンはセッションごとに発行し、フォームのhidden項目`_csrf`で送る。
- **JSPの直接参照:** ビューは`WEB-INF/views`に置き、URLで直接開けないようにする。

## 8. 動作確認

`verify.sh`がTomcatを起動し、次の13項目を確認する。実行方法は[README](../README.md)を参照。

| 分類         | 確認内容                                                                  |
| ------------ | ------------------------------------------------------------------------- |
| 表示         | コントローラーとJSP、Tomcat 12での動作、`mvc.uri()`、HTMLエスケープ、JSTL |
| CSRF         | トークンの出力、トークンなしのPOSTの拒否                                  |
| 入力検証     | エラーが`BindingResult`に届き、画面に出ること                             |
| リダイレクト | 303応答、メッセージが1回だけ出ること（2項目）                             |
| 文字コード   | 日本語のフォーム送信                                                      |
| ログ         | 起動から確認終了までに`SEVERE`がないこと                                  |

**最新の結果:** 2026-12-18 22:50（JST）、13項目すべて合格。環境はmacOS、Java 25.0.2、Tomcat 12.0.0-M1-dev（12/18 22:39 JSTビルド）、Krazo 4.1.0-SNAPSHOT（12/18 18:14 JSTビルド）。

Java 21はビルド対象のバージョンだが、Java 21での実行は未確認。

## 9. 既知の制約と課題

| 項目                     | 内容                                                                                                                                                                                          | 対応方針                                                     |
| ------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| 停止時の`SEVERE`ログ     | アプリケーションの停止時に、JerseyのオブジェクトがThreadLocalに残るという警告が2件出る。JerseyのCDI連携が原因と推定しているが、未特定。再デプロイを繰り返すとメモリが解放されない可能性がある | 再デプロイを繰り返して影響を確認し、再現すれば上流に報告する |
| `SEVERE`の確認範囲       | `verify.sh`はTomcatの停止前にログを調べるため、上記の警告を検出できない                                                                                                                       | 停止後のログも調べるようにする                               |
| スナップショットへの依存 | KrazoとTomcatの中身が日々変わり、同じビルドを再現できない                                                                                                                                     | 正式版が出たら`krazo.version`と`tomcat.version`を差し替える  |
| Tomcat 11以前            | `krazo-tomcat`の対象外                                                                                                                                                                        | 対応しない                                                   |
| データの保管             | メモリ上のみで、再起動すると消える。一覧は全利用者で共有される                                                                                                                                | サンプルとして許容する                                       |
| 入力エラー時の再表示     | 入力した値がフォームに残らない                                                                                                                                                                | 必要になれば`Models`に入れて再表示する                       |
| セッションの利用         | CSRFトークンをセッションに保存するため、最初のアクセスでセッションが作られる。複数台構成では、セッションの共有などが必要になる                                                                | 必要になればCookie方式のトークンに切り替える                 |

## 10. 参考

- [Eclipse Krazo ダウンロードページ（Apache Tomcat）](https://eclipse-ee4j.github.io/krazo/downloads/#apache-tomcat)
- [Eclipse Krazo ドキュメントのTomcatの章](https://github.com/eclipse-ee4j/krazo/blob/main/documentation/src/main/asciidoc/_tomcat.adoc)
- [Eclipse Krazo ソースコード](https://github.com/eclipse-ee4j/krazo)
