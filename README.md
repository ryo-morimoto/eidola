# Tachikoma — 非中央集権型分散自律エージェントインフラ

> [!IMPORTANT]
> **Archived (2026-02-25):** 具体的なユースケース未確定のため、このプロジェクトはアーカイブしました。新規開発は停止しています。再開条件は `ARCHIVE.md` を参照してください。

> エージェントはネットワーク自体に存在する。サーバーに依存せず、増えるほど強くなる。

---

## 目的

**なぜこれを作るか**: 現在のマルチエージェントシステムは役割を人間が設計しなければ機能しない。均質なエージェント群は同じ判断しかできず、役割を外から与えると設計者の意図の外に出た問題を解けない。さらに根本的な問題として、既存のシステムはすべて「どこかのインフラに依存して存在する」——サーバーが落ちればエージェントも消える。

エージェントがネットワーク自体に存在し、経験を通じて自然に役割を分化し、増殖するほど集合知が高まるインフラを作る。

**なぜ今か**: arXiv:2411.03252（2024）で「同一モデルのエージェントが経験の差異だけで性格を分化させる」ことが実証された。arXiv:2502.08788（NeurIPS 2025）でモデル均質性がマルチエージェントの根本失敗原因と特定された。分散ストレージと合意プロトコルの成熟（IPFS、CRDT、DHT）が実装を現実的にした今が着手のタイミングだ。

---

## 解かないこと（スコープ外）

コーディングエージェントへ：以下は実装してはならない。

- 汎用ワークフローエンジン（LangGraph / CrewAI の代替ではない）
- LLM のファインチューニング
- リアルタイム性の保証（eventual consistency ベース）
- Byzantine fault tolerance（初期スコープ外）
- **中央集権的なエンティティ全般**: 中央ディスパッチャー、中央レジストリ、中央ストレージ。「誰かが管理する」設計は一切入れない
- **実際のブロックチェーン・トークン発行**: 概念（追記専用台帳・合意・検証可能性）を使うが、既存パブリックチェーンへの依存・暗号資産の発行はしない
- **ACP（IBM BeeAI）の実装**: 2025年9月に A2A へ統合・廃止済み
- **Rust での実装**: 採用しない。理由は下記「可搬性とMoonBit」参照

---

## 制約

- **言語**: MoonBit（全フェーズ）。Phase 0〜1 は `moon run` でネイティブ実行。Phase 2 で Wasm ターゲットに切り替え、以降は wasmtime で実行する。外部ライブラリとの FFI は Phase 0〜1 は MoonBit native FFI、Phase 2〜 は wasmtime host FFI に移行する
- **通信プロトコル**: A2A（JSON-RPC 2.0 over HTTPS）。各エージェントは A2A サーバー兼クライアントとして動作する
- **エージェントのアイデンティティ**: Ed25519 鍵ペア。公開鍵がエージェント ID。ホストが変わっても秘密鍵を持つ限り同一エージェントとして認識される
- **Ghost Layer の保存**: コンテントアドレス型分散ストレージ（Phase 0〜1 はローカルファイル仮置き、Phase 2 以降は未解決問題 #1 で確定）
- **Fact Layer には確定的情報のみ記録する**: タスクの完了判断（推論）はFactではない。詳細は下記「Fact Layerの設計思想」参照
- **エージェントは同一ベースモデルを使う**: divergence の源泉を経験のみに限定するため

---

## MoonBit v0.8 開発環境（2026-02 更新）

このリポジトリは MoonBit v0.8 を前提に開発環境をブートストラップ済み。
運用は `mizchi/moonbit-template` と `mizchi/moonbit-practice` のワークフローをベースにしている。

### 1) ローカルセットアップ

```bash
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
export PATH="$HOME/.moon/bin:$PATH"
moon version
moon update
just
```

`just` がない場合は以下を直接実行する。

```bash
moon fmt
moon check --deny-warn --target js
moon test --target js
moon run src/main --target js
```

`native` ターゲットの検証（`just target=native check test`）にはシステムの C コンパイラ（`gcc` もしくは `clang`）が必要。

### 2) 現在の開発ワークフロー（mizchi流を反映）

- `just` で `fmt/check/test/run/info/release-check` を統一
- pre-commit で `moon check --deny-warn` と `moon fmt` を実行
- CI は `js` / `native` のマトリクスで `check` + `test`
- snapshot test は `inspect(...)` + `moon test --update`
- シンボル探索・リネームは `moon ide`（`peek-def`, `find-references`, `rename`）を優先

初期構成として以下を配置済み:

- `moon.mod.json`
- `src/moon.pkg`, `src/lib.mbt`, `src/lib_test.mbt`, `src/lib_bench.mbt`
- `src/main/moon.pkg`, `src/main/main.mbt`
- `justfile`, `.pre-commit-config.yaml`, `.github/workflows/ci.yml`, `AGENTS.md`

### 3) v0.8 で採用する実務ルール

- `moon.pkg.json` ではなく `moon.pkg`（DSL）を使う
- ループの終了値は `nobreak` を使う（`for ... else` は廃止方向）
- `declare` で仕様先行の骨組みを作る（未実装は warning）
- `moon install` を依存解決用途に使わない（`check/build` が依存同期）
- 調査メモ: `docs/research/moonbit_v0_8_practice.md`

---

## Fact Layer の設計思想

Fact Layerは「確定的・取り消し不可な情報」だけを記録する台帳だ。金融取引における settlement の概念に近い。

**Factになるもの（確定的）:**
- エージェントが特定タスクに参入した事実（署名付き）
- タスクが投入された事実（内容・時刻・投入者署名）
- 複数エージェントの評価が閾値を超えた事実（後述の評価メカニズム参照）

**Factにならないもの（推論・暫定）:**
- 「このタスクは完了した」というエージェント単独の判断
- 「結果が正しい」という評価（一エージェントの判断は主観）

**タスクの状態は Fact ではなく別途管理する:**

```
submitted
  └─→ in_progress（参入エージェントが Fact Layer に記録）
        └─→ tentative_complete（実行エージェントが宣言。Fact ではない）
              ├─→ confirmed（複数エージェントの評価が閾値超え → Fact Layer に記録）
              └─→ reopened（「実は完了していなかった」→ 新タスクとして作成）
                    └─→ 新タスクは parent_task_id で元タスクと連鎖
```

`reopened` の場合は元タスクを変更しない（Fact の追記不可原則）。新タスクに `parent_task_id` を付与し連鎖を台帳に記録する。これは金融の「取引訂正を新規取引として記録する」手法と同じ考え方だ。

---

## 三層の設計

| 層 | 名称 | 性質 | 実体 |
|----|------|------|------|
| 個人 | Ghost Layer | 非共有・発散させる | preference_vector、task_history。分散ストレージに永続 |
| 共有 | Fact Layer | CRDT で収束・追記専用・確定的情報のみ | タスク参入記録、confirmed 記録。分散台帳として全エージェントが保持 |
| ネットワーク | Discovery Layer | DHT ベース | エージェントの公開鍵・エンドポイント・capabilities の分散レジストリ |

---

## アーキテクチャの概念図

```
┌─────────────────────────────────────────────────────┐
│  エージェント = Ed25519鍵ペア + Ghost（分散ストレージ） │
│                                                      │
│  ┌──────────┐  A2A  ┌──────────┐  A2A  ┌──────────┐ │
│  │Agent A   │◄─────►│Agent B   │◄─────►│Agent C   │ │
│  │(Ghost_A) │       │(Ghost_B) │       │(Ghost_C) │ │
│  └────┬─────┘       └────┬─────┘       └────┬─────┘ │
│       │                  │                  │       │
│  ┌────┴──────────────────┴──────────────────┴────┐  │
│  │      Fact Layer（CRDT 追記専用分散台帳）        │  │
│  │  参入記録・confirmed記録のみ（推論は記録しない） │  │
│  └───────────────────────────────────────────────┘  │
│                                                      │
│  ┌───────────────────────────────────────────────┐  │
│  │    コンテントアドレス分散ストレージ             │  │
│  │    Ghost_A / Ghost_B / Ghost_C（永続）          │  │
│  └───────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────┘
```

---

## 未解決問題

### 探索が必要なもの（実装前に選択肢を出して人間が選ぶ）

**コーディングエージェントへ：以下は人間と探索フェーズを経てから実装する。
「選択肢・比較軸・リスク」を提示することが探索フェーズの成果物であり、勝手に決定しないこと。**

#### #1 Ghost の分散ストレージ選択
Ghost を「どこに」「どの形式で」永続するかが未確定。
- **探索すべき軸**: レイテンシ（取得速度）、オフライン動作可否、ホスト非依存性、実装コスト
- 候補 A: IPFS（コンテントアドレス・CID参照・ピンニング戦略が必要）
- 候補 B: libp2p + DHT（公開鍵でルックアップ・インフラ不要・実装コスト高）
- 候補 C: 分散KVS（iroh等・Phase 2 以降は wasmtime FFI 経由で利用・CIDベース）
- **Phase 0 の仮置き**: ローカルファイル（`~/.tachikoma/ghost/{pubkey}.cbor`）。スキーマは分散化前提で設計する

#### #2 Fact Layer の合意モデル
追記専用分散台帳の実装方式が未確定。
- **探索すべき軸**: 収束保証の強さ、スループット、エージェント増殖時のスケーリング
- 候補 A: CRDT（OR-Set / G-Counter / LWW-Map）——数学的収束保証、MoonBit で実装・Wasm 出力可能
- 候補 B: 署名付きDAG（各エージェントが署名付きブロックを追記、Gossipで伝播）——ブロックチェーン的、検証可能性が高い
- 候補 C: 候補A（CRDT）を先行実装し、候補Bの評価はPhase 2完了後
- **Phase 0 の仮置き**: 各Ghostローカル記録。Phase 2で選択した方式に移行

#### #3 エージェント増殖のブートストラップ設計
新規エージェントが中央レジストリなしでネットワークに参加する方法が未確定。
- **探索すべき軸**: 参加速度、中央依存度、Ghost初期化の戦略
- 候補 A: シードピアを環境変数で与え、libp2p DHT でピア発見（Bitcoin的）
- 候補 B: mDNS によるローカル発見 + 手動シードによる広域展開
- **Phase 0 の仮置き**: 環境変数 `TACHIKOMA_PEERS` でシードピア静的設定

#### #4 タスク結果の評価メカニズム（旧: evaluation_fn の検証可能性）
タスクは本質的に曖昧であり確定的な評価関数（スマートコントラクト的なもの）を構築できない。
「実行エージェント自身が完了を判断する」は信頼性が低い。

- **問題の核心**: 誰がどのように「tentative_complete → confirmed」を決定するか
- **方向性**: 複数エージェントが成果物を評価し、一定数の評価が閾値を超えたら confirmed とする仕組みが有望（→ #6 と統合）
- **探索すべき軸**: 評価エージェントをどう選ぶか・評価の重みをどう決めるか・悪意ある評価をどう排除するか
- **Phase 0 の仮置き**: 実行エージェント自身が完了を宣言し、そのまま tentative_complete とする（評価メカニズムはPhase 1探索）

#### #5 CRDT と Divergence のトレードオフ
Fact Layer の同期範囲が広いほど divergence が圧縮される可能性がある。
- **探索すべき軸**: 同期範囲 × Ghost 間コサイン距離の実測関係
- **Phase 1 で測定**: 同期範囲を変えながら preference_vector 間距離を計測し、どこが転換点かを探索する

---

### HitL 必須のもの（不可逆な決定。人間の判断が出るまで実装しない）

**コーディングエージェントへ：以下は「なぜ不可逆か」を理解した上で止まること。**

#### #6 完了判断の分散化と評価メカニズムの設計
#4 の探索結果を踏まえて、「複数エージェントによる評価」を具体的にどう設計するかを確定する。
- **不可逆な理由**: 評価メカニズムの設計がタスクスキーマ・Fact Layerへの記録フォーマット・score計算式を根本的に決定する。後から変えると全データの再設計が必要
- **確定後に決まること**: 評価エージェントの選定ロジック、評価閾値、confirmed 記録のスキーマ、tentative_complete の有効期限
- **Phase 0 の仮置き**: 実行エージェント自身が tentative_complete を宣言。評価メカニズムは Phase 1 探索後に #6 として人間が確定する

---

## プロジェクト成功の定義（検証基準）

| # | 成功条件 | 測定方法 | 対応フェーズ |
|---|----------|---------|-------------|
| 1 | ホスト独立性 | エージェントのホストを強制終了・再起動したとき、Ghost が復元され参入判断が継続できる | Phase 1 |
| 2 | 役割の自己組織化 | T=200 タスク時点でエージェント間の参入類型分布が Shannon エントロピー ≥ 均等分布の 60% | Phase 1 |
| 3 | Divergence の持続 | Fact Layer 同期 100 サイクル後も Ghost 間コサイン距離が同期前の 70% 以上 | Phase 2 |
| 4 | 増殖スケーリング | エージェントを 2 体 → 8 体 → 32 体に増やしたとき、既存エージェントの参入判断精度が劣化しない | Phase 2 |
| 5 | 非線形な知識結合 | N 体協働スコアが 1 体 & 単純アンサンブルを統計的に上回る | 未定 |

---

## システムの動作原理

```
新規タスクが任意のエージェントに投入される
      │
      ▼ Gossip 伝播（A2A message/send、fanout=3、ttl_hops でループ防止）
      │
各エージェント（Ed25519 で認証された独立個体）が自律計算:
  score = 0.5 * similarity         ← Ghost の preference_vector とのコサイン類似度
        + 0.2 * (1 - current_load)
        + 0.2 * success_rate       ← confirmed 記録から（Phase 0: Ghost ローカル）
        + 0.1 * cost_ratio
      │
  score > θ(=0.5)  →  Fact Layer に「参入宣言」を追記（署名付き）→ 実行
  score ≤ θ        →  decline → Gossip 転送だけ行い別タスクを待つ
      │
実行完了時:
  └─→ tentative_complete を宣言（Fact ではない・暫定状態）
        │
        ├─→ 評価エージェントが成果を評価（#4探索・#6確定後の仕組み）
        │     └─→ 閾値超え → confirmed → Fact Layer に記録
        │                     Ghost を更新・分散ストレージに書き込み
        │
        └─→ 「実は未完了」と判明
              └─→ 新タスクを作成（parent_task_id = 元タスクのID）
                    Fact Layer に「再オープン記録」を追記（元タスクは変更しない）
```

---

## 実装フェーズ

### 【探索フェーズ】Phase 0 & 1 — 仮説の検証

> 目的は「タチコマ仮説が成立するか」の実証と、未解決問題 #1〜#5 の探索。
> 分散インフラの完成形はまだ作らない。仮置きで動かし、実証されてから本実装に移る。

---

### Phase 0 — 参入判断ループの動作確認（目安 2 週間）

**技術**: MoonBit（native ターゲット、`moon run`）+ Redis（排他制御のみ）+ OpenAI Embeddings API

Phase 0〜1 は wasmtime 不要。HTTP・Redis との通信は MoonBit native FFI で直接実装する。

**Phase 0 の仮置き一覧（後で変える）:**

| 項目 | 仮置き | 本実装での変更先 |
|------|--------|----------------|
| Ghost 保存 | ローカル CBOR ファイル | 分散ストレージ（未解決問題 #1） |
| エージェント ID | UUID v4 | Ed25519 公開鍵 |
| Fact Layer | Ghost ローカル記録 | CRDT 分散台帳（未解決問題 #2） |
| ピア発見 | 環境変数 `TACHIKOMA_PEERS` で静的設定 | DHT（未解決問題 #3） |
| 完了評価 | 実行エージェント自身が宣言 | 複数エージェント評価（未解決問題 #4・#6） |
| 排他制御 | Redis SETNX | Fact Layer への参入宣言（Phase 2） |

**依存設定（v0.8 推奨）:**

`moon.mod.json`（モジュール依存）:

```json
{
  "name": "tachikoma/agent",
  "deps": {
    "moonbitlang/core": "*"
  }
}
```

`agent/moon.pkg`（パッケージ設定、`moon.pkg.json` の後継 DSL）:

```moonbit
import {
  "moonbitlang/core",
}
```
Phase 0〜1 は native ターゲット（`moon run`）で実行。HTTP・Redis・Embeddings API との通信は MoonBit native FFI で直接実装する。Phase 2 で Wasm ターゲットに切り替え、FFI は wasmtime host 側に移行する。

**Ghost のデータ構造:**
```moonbit
pub struct Ghost {
  agent_id : String          // Phase 0: UUID、Phase 2: Ed25519 公開鍵（hex）
  preference_vector : Array[Double]  // 1536次元（text-embedding-3-small）
  task_history : Array[TaskRecord]
}

pub struct TaskRecord {
  task_type : String
  outcome : Outcome
  embedding : Array[Double]
}

pub enum Outcome { Success; Fail }
```

**タスクのデータ構造:**
```moonbit
pub struct Task {
  task_id : String
  parent_task_id : String?   // 再オープン時に元タスクを参照
  description : String
  task_type : String
  complexity_hint : Double   // デフォルト 1.0。ゼロ禁止
  deadline : String          // ISO8601
  reward : Double
  ttl_hops : Int             // Gossip の残り転送回数
  state : TaskState
}

pub enum TaskState {
  Submitted
  InProgress(String)                         // agent_id
  TentativeComplete(String, String?)         // agent_id, result_cid?
  Confirmed
  Reopened(String)                           // new_task_id。元タスクは変更しない
}
```

**preference_vector の更新ロジック:**
```moonbit
fn update_preference(ghost : Ghost, embedding : Array[Double], outcome : Outcome) -> Ghost {
  let delta = normalize(embedding)
  let signed_delta = match outcome {
    Fail => delta.map(fn(x) { -x })
    Success => delta
  }
  let new_vec = if ghost.preference_vector.is_empty() {
    signed_delta
  } else {
    let blended = ghost.preference_vector.mapi(fn(i, p) { 0.7 * p + 0.3 * signed_delta[i] })
    normalize(blended)
  }
  { ..ghost, preference_vector: new_vec }
}
```

**完了基準:**

| WHEN | THEN |
|------|------|
| タスクが任意のエージェントに投入されたとき | fanout=3 の Gossip が連鎖し、全エージェント（8 体）に 5 秒以内に伝播する |
| score が計算されたとき | θ=0.5 との比較で accept/decline が自律決定される |
| 複数エージェントが同一 task_id に accept したとき | Redis SETNX で先着 1 体が担当する |
| エージェントのプロセスを強制終了して再起動したとき | CBOR ファイルから Ghost が復元され参入判断が再開する |
| タスクが tentative_complete になったとき | `TaskState::TentativeComplete` が記録される（Factには記録しない） |
| 再オープンが発生したとき | 新タスクに `parent_task_id` が設定される |
| エージェント数を 2 → 4 → 8 に増やしたとき | システムがクラッシュしない |

**Phase 0 スコープ外**: IPFS、DHT、Ed25519 認証、CRDT 実装、評価メカニズム（#4・#6）、divergence 測定

---

### Phase 1 — Divergence の実証 + 未解決問題の探索（目安 2〜4 週間）

**二つの目的を並走させる:**

1. **divergence の実証**: preference_vector が経験の差異によって発散するかを測定
2. **未解決問題 #1〜#5 の探索**: 各候補の選択肢・比較軸・リスクをエージェントに出させ、人間が選択肢を持てる状態にする

**完了基準:**

| WHEN | THEN |
|------|------|
| T=100 タスクを処理したとき | preference_vector 間距離が Phase 1 開始時ベースラインより統計的に有意に大きい（p < 0.05） |
| 異なる task_type を主に経験したエージェント同士を比較したとき | 同一 task_type を経験した同士より距離が大きい |
| ホストを再起動して Ghost を復元したとき | 復元前後で preference_vector が一致し参入傾向が継続する |
| 未解決問題 #1〜#5 の探索が完了したとき | 各問題について「候補の比較・推奨・リスク」が docs/exploration/ に文書化されている |

**Phase 1 中の禁止事項**: score 計算式を変更しない（発散測定が汚染される）

---

### 【実行フェーズ】Phase 2 — 分散化の本実装

> Phase 1 の全完了基準 + 未解決問題 #1〜#5 の人間による確定後に着手すること。

**主要な移行:**

| 仮置き | 本実装 | 確定問題 |
|--------|--------|---------|
| ローカル CBOR | 分散ストレージ（IPFS or DHT） | #1 |
| UUID | Ed25519 鍵ペア（`ed25519-dalek`） | — |
| Ghost ローカル記録 | CRDT 分散台帳（MoonBit実装）| #2, #5 |
| 環境変数ピアリスト | libp2p DHT によるピア発見 | #3 |
| 実行エージェント自身が宣言 | 複数エージェント評価メカニズム | #4, #6 |
| Redis SETNX | Fact Layer への参入宣言（署名付き） | — |

**完了基準:**

| WHEN | THEN |
|------|------|
| ホストを変更したとき | 秘密鍵があれば同一エージェントとして Ghost を復元できる |
| Fact Layer が同期されたとき | CRDT が矛盾なく収束する |
| タスクが再オープンされたとき | 新タスクに parent_task_id が設定され Fact Layer に連鎖記録される |
| エージェントを 32 体に増やしたとき | 既存エージェントの score 計算精度が統計的に劣化しない |

---

## 技術選定の根拠

| 技術 | 役割 | 選定理由 |
|------|------|---------|
| MoonBit | 全実装言語 | Wasm をファーストターゲットとして設計された言語。どのホスト・OS・ランタイムでも同一 Wasm バイナリが動く（可搬性）。型安全・GC対応・コンパクトな出力。エージェントの「ネットワーク自体に存在する」設計目的と言語レベルで整合する |
| A2A（Agent2Agent Protocol） | エージェント間通信 | 各エージェントがサーバー兼クライアント。中央ブローカーなしで peer-to-peer 通信が成立する |
| Ed25519（`ed25519-dalek`） | エージェント ID | ホスト非依存の永続アイデンティティ。署名により Fact Layer への記録が検証可能になる |
| CRDT（MoonBit 実装） | Fact 分散台帳 | 中央コーディネーターなしで数学的収束保証。追記専用の意味論と相性が良い。MoonBit → Wasm のため任意のホストで実行できる |
| libp2p（ホスト側 FFI） | ピア発見・DHT（Phase 2〜） | Kademlia DHT による分散ピア発見。Phase 2 以降、wasmtime FFI 経由で呼び出す |
| Redis（Phase 0〜1 のみ） | 排他制御の仮置き | Phase 0〜1 に限定。Phase 2 で Fact Layer への署名付き参入宣言に置き換える |
| wasmtime | Wasm ホストランタイム（Phase 2〜） | Phase 0〜1 は不要。Phase 2 で Wasm ターゲットに切り替えるタイミングで導入する |

**可搬性と MoonBit:**
エージェントが「ネットワーク自体に存在する」ためには、特定のホスト・OS・ランタイムに依存しないことが必要だ。MoonBit は Wasm をファーストターゲットとして設計されており、コンパイル出力の Wasm バイナリは wasmtime・wasmer・ブラウザ・組み込みデバイス上で動く。Phase 0〜1 は `moon run` でネイティブ実行して開発速度を優先し、Phase 2 で Wasm ターゲットに切り替えて可搬性を得る。言語は変えずにターゲットだけを切り替えるため、コードの書き直しは最小になる。

**ブロックチェーン概念をどう使うか:**
- **追記専用台帳**: Fact Layer は一度記録したファクトを変更・削除しない
- **署名による検証可能性**: 全 Fact エントリにエージェントの Ed25519 署名を付与
- **コンテントアドレス**: Ghost のアドレスは内容のハッシュから決まる（IPFS の CID 的）
- **分散合意**: CRDT が中央なしで収束を保証する
- **連鎖記録**: 再オープンタスクは parent_task_id で元タスクと連鎖（金融の訂正取引と同じ概念）

---

## ディレクトリ構造

> 以下は目標とする最終構成。
> 現在のブートストラップ実装は `src/` + `justfile` + CI + pre-commit（v0.8運用）を先行配置している。

```
/
├── README.md
├── moon.mod.json                 # MoonBit モジュール定義
├── agent/                        # エージェントコア（MoonBit パッケージ）
│   ├── moon.pkg
│   ├── main.mbt                  # エントリーポイント
│   ├── server.mbt                # A2A サーバー（Phase 0〜1: native FFI、Phase 2〜: wasmtime FFI）
│   ├── card.mbt                  # Agent Card（/.well-known/agent.json）
│   ├── gossip.mbt                # Gossip 伝播（fanout・ttl_hops管理）
│   ├── identity.mbt              # エージェント ID（Phase 0: UUID、Phase 2: Ed25519）
│   ├── decision.mbt              # 参入判断スコア計算
│   ├── ghost.mbt                 # Ghost Layer（Phase 0: ローカルJSON、Phase 2: 分散）
│   └── fact_client.mbt           # Fact Layer（Phase 0: ローカル、Phase 2: CRDT台帳）
├── types/                        # 共有データ構造
│   ├── moon.pkg
│   ├── task.mbt                  # Task・TaskState・parent_task_id
│   ├── ghost.mbt                 # Ghost・TaskRecord・Outcome
│   └── fact.mbt                  # Fact エントリの型定義
├── crdt/                         # Phase 2〜: CRDT 実装（MoonBit）
│   ├── moon.pkg
│   ├── or_set.mbt
│   ├── g_counter.mbt
│   └── gossip.mbt
└── host/                         # Phase 2〜のみ: Wasm ホスト（wasmtime wrapper）
    ├── main.rs                   # wasmtime でエージェント Wasm を起動する薄いホスト
    └── ffi/
        ├── http.rs               # A2A HTTP FFI
        ├── redis.rs              # Redis FFI
        └── storage.rs            # Ghost ストレージ FFI
├── experiments/
│   ├── phase0/
│   ├── phase1_divergence/
│   └── phase2_distributed/
└── docs/
    ├── exploration/              # Phase 1 で生成する未解決問題の探索結果
    │   ├── 01_ghost_storage.md
    │   ├── 02_fact_consensus.md
    │   ├── 03_bootstrap.md
    │   ├── 04_evaluation_mechanism.md
    │   └── 05_crdt_divergence.md
    ├── research/
    │   └── moonbit_v0_8_practice.md
    └── research_refs.md
```

---

## 構想メモ（実装予定未確定）

> 以下はアイデアとして面白いが、現時点では実装を約束しない。
> Phase 2 完了後に改めて評価する。

### Wasm Kernel によるエージェント実行環境

MoonBit → Wasm の延長線上に、OS カーネル的な実行層を作るアイデア。

**何が面白いか**: wasmtime の Capability-based security を使えば、エージェントごとにアクセスできるリソース（ネットワーク・ストレージ・CPU）を細粒度で制限できる。K8s の Pod 単位よりはるかに細かい。エージェントが「ネットワーク自体に存在する」設計と相性が良い。

**具体的には**:
- ホスト間移行: 秘密鍵 + Ghost CID さえあればゼロダウンタイムで別ホストへ移動
- Capability 制限: エージェントごとに「このネットワークアドレスにしか接続できない」などを設定
- エージェントのライフサイクル管理: `INITIALIZING → ACTIVE → RETIRING → RETIRED` をカーネルが追跡

**評価タイミング**: Phase 2 完了後、分散化が安定したら着手可否を判断する。

---

## 参照論文・仕様

| ID | タイトル | 関連 |
|----|----------|------|
| a2aproject/A2A (Linux Foundation) | Agent2Agent Protocol 仕様 | エージェント間通信プロトコル |
| arXiv:2411.03252 | 東京大学: 同一モデルエージェントの自発的性格分化 | Divergence の実証 |
| arXiv:2502.08788 | Zhang et al. (NeurIPS 2025): Multi-Agent Debate の失敗モード | 均質性問題の根拠 |
| arXiv:2504.00587 | AgentNet (NeurIPS 2025): 中央オーケストレーターなし MAS | 分散構造の先行研究 |
| Smith (1980) IEEE | Contract Net Protocol | 差異把握のための古典 |
| MoonBit Blog (2026-02-09) | MoonBit 0.8.0 Released | v0.8 の移行ポイント（`moon.pkg`、`declare`、`nobreak`） |
| mizchi/moonbit-template | MoonBit project template | 開発ワークフロー（`just`、CI、pre-commit）の実装参考 |
| mizchi/moonbit-practice | MoonBit best-practices plugin | `moon ide` 中心の探索/リファクタ運用 |
| zenn.dev/mizchi/articles/introduce-moonbit | MoonBit が WebAssembly 時代の理想(の原型)だった | MoonBit 採用背景の実践知 |
