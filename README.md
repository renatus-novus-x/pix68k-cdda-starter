# pix68k-cdda-starter

[![pix68k (macOS)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml) [![pix68k (Ubuntu)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml) [![pix68k (Windows)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml)

[English](README.en.md) | [日本語](README.md)

X68000 エミュレータ [pix68k](https://github.com/j3tm0t0/pix68k) で、CD の音声トラック（CD-DA）を鳴らすためのスターターキットです。スクリプトを2つ実行するだけで、CD-ROM ドライバ組み込み済みの Human68k 環境が自動で組み上がり、付属のテストディスク（著作権フリー、全5トラック）を CD プレイヤーで再生できるところまでたどり着けます。Human68k やドライバの入手、起動用 HDD イメージの作成は、すべてスクリプトが面倒を見ます。

## クイックスタート

1. pix68k を用意する — `00-build_pix68k.bat`（Windows）または `./00-build_pix68k.sh`（macOS / Ubuntu）を実行してビルドするか、ビルド済みのバイナリを `work/bin/` に置く
   - Windows：追加のインストールは不要です（ビルドに必要な MSYS2 は自動で導入されます。Visual Studio も不要です）
   - macOS：Homebrew が必要です（依存パッケージと LZH 展開用の lhasa は自動で導入されます）
   - Ubuntu：依存パッケージは sudo で自動導入されます
   - 所要時間の目安は、初回は導入を含めて10〜20分、2回目以降は数分です
2. （任意）実機から吸い出した CG ROM があれば `work/rom/CGROM.DAT` に置く。無ければ代替が自動生成されます
3. `01-start.bat`（Windows）または `./01-start.sh`（macOS / Ubuntu）を実行する

Human68k が起動したら、CD は D ドライブに見えます。`CDC /L` で曲目一覧（5トラック）、`CDC ALL` で全曲再生です。1トラック目は 1kHz のテストトーンが鳴ります。

詳しい手順や、うまくいかないときの対処は [手順ドキュメント](docs/guide.md) を参照してください。

## 必要なもの

- pix68k 本体（同梱のビルドスクリプト `00-build_pix68k.bat` / `00-build_pix68k.sh` でビルドできます。ビルド済みバイナリを `work/bin/` に置いて使うこともできます。ビルド済みバイナリは Release 等での再配布はしません。入手したバイナリの再配布もご遠慮ください）
- X68000 の CG ROM イメージ（本リポジトリには含まれません。無い場合はセットアップ時に東雲フォント〈パブリックドメイン〉から代替フォント ROM を自動生成します。実機から吸い出したものがあればそちらが優先されます。IPL ROM はスクリプトが無償公開版を取得します）
- Human68k と関連ソフトは、セットアップスクリプトが配布元から取得します

## 含まれるもの

- `cdda/` — 著作権フリーの CD-DA テストディスク
  - `CD60_TEST.WAV` + `CD60_TEST.CUE`：音楽 CD 形式（オーディオのみ 5 トラック）。スタートスクリプトの既定はこちら
  - `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE`：データトラック（ISO 9660）＋オーディオ 5 トラック。CD-ROM としてのデータ読み取りも確認したい場合用
  - トラック内容は `cdda/TRACKS.txt` を参照（テストトーン、ステレオ確認、自作アルペジオ、周波数スイープ）。すべて合成・生成したデータで、第三者の著作物を含みません
  - ファイル名は SCSI の機器種・ID・セクタ長を表す命名に合わせています（`HD00_1024` = ハードディスク ID 0・セクタ長 1024 バイト、`CD60` = CD ID 6・LUN 0）
- `cdstop/` — CD-DA の停止が効くかを確認する自作プログラム CDSTOP（ソース同梱）。HDD イメージのルートに入るので、起動後に `CDSTOP` と打つだけで試せます。SX-Window 用 CD プレイヤー SXCDP の停止ボタンと同じ、CD コントロールコール経由の停止を再現するもので、SX-Window 環境なしで試せるよう切り出したものです
- 手順ドキュメント（関連ソフトへのリンク付き）— [docs/guide.md](docs/guide.md)
- セットアップスクリプト（関連ソフトと Human68k を取得し、HDD イメージを生成して起動する）
  - Windows：`01-start.bat`、macOS / Ubuntu：`01-start.sh`
- pix68k のビルドスクリプト（ワークフローと同じ手順を手元で実行し、`work/bin/` へ配置）
  - Windows：`00-build_pix68k.bat`、macOS / Ubuntu：`00-build_pix68k.sh`（削除は `99-remove_build_env.bat` / `99-remove_build_env.sh`）
- GitHub Actions による pix68k の自動ビルド（Windows は fork 版、macOS / Ubuntu は本家）

## 背景

pix68k の CD-ROM エミュレーションは、CD-DA の再生コマンド（PLAY AUDIO など）に対応しています。ところが、実際に音声トラックを鳴らすには「CD-DA 対応の CD-ROM ドライバを組み込んだ Human68k 環境」と「データトラックだけではない CD イメージ」が必要で、そこまでの道のりが分かりにくいのが現状です。このリポジトリは、その環境一式をスクリプトで自動構築し、「起動して、CD プレイヤーで、テストディスクの音が鳴る」ところまでを再現可能にすることを目的とします。

## 制約事項

- ビルド済み pix68k バイナリは再配布しません。各自でビルドするか、配布元から入手してください
- 代替 CG ROM は東雲フォントから生成するため、字形は実機のフォントとは異なります。実機から吸い出した CG ROM を置けばそちらが使われます
- Windows 版 pix68k の実行には DLL が3つ（SDL2.dll、SDL3.dll、libiconv-2.dll）必要です。ビルドスクリプトが揃えますが、手作業でコピーする場合は3つとも必要です（詳細は手順ドキュメント）
- macOS では LZH の展開に lhasa が必要です（ビルドスクリプトが自動で導入します）

## 状態

Windows / macOS / Ubuntu のすべてで、実機にてビルドから起動、CD-DA 再生まで動作確認済みです（2026-12-10、X68030 構成で Human68k 起動、CD の D ドライブ認識、CDC での再生まで確認）。

## Pi68K について

本キットで生成する起動用 HDD イメージとテストディスクは、[Pi68K](https://beta.studio-r.tokyo/products/pi68k/)（STUDIO-R）でも使えます（2026-12-29、Windows 版 0.2.17 で確認）。ただし起動スクリプトは pix68k 用なので、Pi68K では手作業で割り当ててください。SCSI ディスクには外付け SCSI ボードの ROM（`scsiexrom.dat`、本キットには含まれません）が必要です。生成済みの `work/HD00_1024_CDDA.HDS` を SCSI 0、混合版テストディスク `cdda/CD60_TEST_MIXED.CUE` を SCSI 6 に割り当て、BOOT を SCSI0 にすると Human68k が起動し、CD は D ドライブに見えます。データトラックが1トラック目になるため、音声は2〜6トラック目です（`CDC 2` で 1kHz テストトーン）。

テストディスクは混合版 `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE` を使います。全オーディオ版 `CD60_TEST.WAV` + `CD60_TEST.CUE` は pix68k 向けの既定で、Pi68K 用ではありません。なお `CDSTOP` による停止は 0.2.17 では効きませんでしたが、0.2.19 で直り、`RESULT: STOPPED` になることを確認しました（2026-12-31、Linux 版）。

## TwinX68 について

本キットで生成する起動用 HDD イメージとテストディスクは、[TwinX68](https://github.com/I-love-rings/TwinX68)（I-love-rings 氏、Windows 用）でも使えます（2027-01-01、v1.1.0 で確認）。ただし起動スクリプトは pix68k 用なので、TwinX68 では手作業で割り当ててください。機種を X68030 にし、生成済みの `work/HD00_1024_CDDA.HDS` をハードディスク、テストディスクを CD-ROM ドライブ（SCSI ID 6）に割り当てると Human68k が起動し、CD は D ドライブに見えます。ROM は TwinX68 の `BIOS` フォルダに別途必要です（本キットには含まれません）。

テストディスクは混合版 `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE` と全オーディオ版 `CD60_TEST.WAV` + `CD60_TEST.CUE` のどちらも認識され、再生できました。なお `CDSTOP` による停止は v1.0.4 では効きませんでしたが、v1.1.0 で直り、`RESULT: STOPPED` になることを確認しました（2027-01-01）。

## 謝辞

本キットは、以下のソフトウェアと資料の上に成り立っています。開発者の皆さまに感謝いたします。

- [pix68k](https://github.com/j3tm0t0/pix68k)（j3tm0t0 氏）— X68000 エミュレータ本体
- [pix68k fork](https://github.com/x68k-xvi/pix68k)（x68k-xvi 氏）— Windows 向けビルド
- Human68k 3.02 と IPL ROM — シャープ株式会社の無償公開版（X68000 LIBRARY 経由で取得）
- CDDRV.SYS — CD-ROM ドライバ（Vector 経由で取得）
- CDC / CDCLUN（TNB製作所）— CD プレイヤー
- [東雲フォント](http://openlab.ring.gr.jp/efont/dist/shinonome/)（efont プロジェクト、パブリックドメイン）— 代替 CG ROM の生成元
- [XEiJ](http://stdkmd.net/xeij/)（Makoto Kamada 氏）— 代替 CG ROM のレイアウトの出典として参照

本プロジェクトの開発（ビルド、エミュレータでの検証、ドキュメント整備）には、Meta のパーソナル AI エージェント Muse を活用しています。

パーソナルエージェントに興味があれば、こちらから Muse を試せます： https://muse.ai/join （参加後48時間以内に「設定」のコード入力で **RARMB6** を使うと、あなたと私の両方にボーナストークンが付きます）
