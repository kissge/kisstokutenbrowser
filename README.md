# kisstokutenbrowser

[Tokuten](https://tokuten.baton8.com/)（早押しクイズの得点管理アプリ）を画面上部に常時表示しつつ、
下部で知らない単語をメモし、そのまま Web 検索できる Flutter アプリ。

## 機能（最小構成）

- 上: Tokuten の WebView（常に表示されるので通信が切れない）
- 下: 単語入力欄 → メモに追加して Google 検索、結果を WebView で表示
  - メモはチップとして並び、タップで再検索・長押しで削除（端末に保存される）
- 中央のバーをドラッグして上下の比率を変更（比率は保存される）
- アプリ表示中は画面を消灯させない
- ホームに戻るなどしてアプリを離れると、Tokuten だけを PiP（小窓）で表示し続け、通信切れを防ぐ
  （Android 8.0 以降。小窓を閉じたり画面を消したりした場合は対象外）
  - 履歴画面（最近使ったアプリ）から直接別アプリに切り替えると、OS の制約で PiP にならない。
    いったんホームに戻ってから別アプリを開くこと
- 戻るボタン: 検索結果の履歴を戻る。戻れないときは 2 回押しで終了

## セットアップ

Flutter SDK と Android SDK を用意したうえで、プラットフォーム用のファイルを生成する
（既存の `lib/main.dart` などは上書きされない）。

```sh
flutter create --org com.example --platforms=android,ios .
flutter pub get
```

生成後、`android/app/src/main/AndroidManifest.xml` の `<manifest>` 直下に以下を追加する
（debug ビルドでは不要だが、release ビルドでは必須）。

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

## 実行

```sh
flutter run
```
