# pix68k-cdda-starter

[![pix68k (macOS)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml) [![pix68k (Ubuntu)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml) [![pix68k (Windows)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml)

[English](README.en.md) | [日本語](README.md)

pix68k で CD-DA（CD の音声トラック再生）を試すための手順とスターターキットです。HDD イメージ自動生成スクリプト、著作権フリーのテスト CD データ、Windows / macOS / Ubuntu 向け自動ビルド（GitHub Actions）を含みます。

## これは何？

X68000 エミュレータ [pix68k](https://github.com/j3tm0t0/pix68k) の CD-ROM エミュレーションは、CD-DA の再生コマンド（PLAY AUDIO など）に対応しています。ところが、実際に音声トラックを鳴らすには「CD-DA 対応の CD-ROM ドライバを組み込んだ Human68k 環境」と「データトラックだけではない CD イメージ」が必要で、そこまでの道のりが分かりにくいのが現状です。

このリポジトリは、その環境一式をスクリプトで自動構築し、「起動して、CD プレイヤーで、テストディスクの音が鳴る」ところまでを再現可能にすることを目的とします。

## 含まれるもの

- `cdda/` — 著作権フリーの CD-DA テストディスク
  - `CD60_TEST.WAV` + `CD60_TEST.CUE`：音楽 CD 形式（オーディオのみ 5 トラック）。スタートスクリプトの既定はこちら
  - `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE`：データトラック（ISO 9660）＋オーディオ 5 トラック。CD-ROM としてのデータ読み取りも確認したい場合用
  - トラック内容は `cdda/TRACKS.txt` を参照（テストトーン、ステレオ確認、自作アルペジオ、周波数スイープ）。すべて合成・生成したデータで、第三者の著作物を含みません
  - ファイル名は SCSI の機器種・ID・セクタ長を表す命名に合わせています（`HD00_1024` = ハードディスク ID 0・セクタ長 1024 バイト、`CD60` = CD ID 6・LUN 0）
- 手順ドキュメント（関連ソフトへのリンク付き）— [docs/guide.md](docs/guide.md)
- セットアップスクリプト（関連ソフトと Human68k を取得し、HDD イメージを生成して起動する）
  - Windows：`01-start.bat`、macOS / Ubuntu：`01-start.sh`
- GitHub Actions による pix68k の自動ビルド（Windows は fork 版、macOS / Ubuntu）
- pix68k のビルドスクリプト（ワークフローと同じ手順を手元で実行し、`work/bin/` へ配置）
  - Windows：`00-build_pix68k.bat`、macOS / Ubuntu：`00-build_pix68k.sh`（削除は `99-remove_build_env.bat` / `99-remove_build_env.sh`）

## 必要なもの

- pix68k 本体（同梱のビルドスクリプト `00-build_pix68k.bat` / `00-build_pix68k.sh` でビルドできます。ビルド済みバイナリを `work/bin/` に置いて使うこともできます。ビルド済みバイナリは Release 等での再配布はしません。入手したバイナリの再配布もご遠慮ください）
- X68000 の CG ROM イメージ（本リポジトリには含まれません。無い場合はセットアップ時に東雲フォント〈パブリックドメイン〉から代替フォント ROM を自動生成します。実機から吸い出したものがあればそちらが優先されます。IPL ROM はスクリプトが無償公開版を取得します）
- Human68k と関連ソフトは、セットアップスクリプトが配布元から取得します

## 使い方

詳しくは [手順ドキュメント](docs/guide.md) を参照してください。概要は次の通りです。

1. pix68k を用意する — `00-build_pix68k.bat`（Windows）または `./00-build_pix68k.sh`（macOS / Ubuntu）を実行してビルドするか、ビルド済みのバイナリを `work/bin/` に置く
2. （任意）実機から吸い出した CG ROM があれば `work/rom/CGROM.DAT` に置く。無ければ代替が自動生成されます
3. `01-start.bat`（Windows）または `./01-start.sh`（macOS / Ubuntu）を実行する

Human68k が起動したら、CD は D ドライブに見えます。`CDC /L` で曲目一覧、`CDC ALL` で全曲再生です。

## 状態

スターターキット一式が揃い、動作確認済みです（X68030 構成で Human68k 起動、CD のデータトラック読み出し、CDC での CD-DA 再生まで確認）。
