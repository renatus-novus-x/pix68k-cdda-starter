# pix68k で CD-DA を試す手順

[English](guide.en.md)

X68000 エミュレータ pix68k 上で、CD-DA（CD の音声トラック）を再生するまでの手順です。同梱のテスト CD データ（著作権フリー、全て合成音）で、ドライバの導入から再生までを通しで確認できます。

## 全体の流れ

1. pix68k のバイナリを用意する
2. CGROM.DAT を用意する（無ければ代替フォント ROM が自動生成されます。実機から吸い出したものがあればそれを使います）
3. スタートスクリプトを実行する（必要なソフトを自動取得し、起動用 HDD イメージを生成して、pix68k を起動する）
4. Human68k が起動したら、CDC でテスト CD を再生する

## 1. pix68k のバイナリ

pix68k 本体は、同梱のビルドスクリプトでビルドできます。Windows は `00-build_pix68k.bat`、macOS / Ubuntu は `00-build_pix68k.sh` を実行すると、依存パッケージの導入からビルドまでを自動で行い、バイナリを `work/bin/` に置きます（スタートスクリプトはそこを探します）。Windows 版のビルドに Visual Studio は不要で、MSYS2 の GCC（MinGW-w64）を使います。なお現在の MSYS2 の SDL2 パッケージは互換層（sdl2-compat）の提供に変わっており、実行時に SDL3.dll も必要です。さらに SDL3.dll は libiconv-2.dll に依存するため、それも無いと「Failed loading SDL3 library.」と表示されて起動しません。ビルドスクリプトは SDL2.dll、SDL3.dll、libiconv-2.dll の3つを `work/bin/` に置くので、手作業でコピーする場合は3つとも揃えてください。MSYS2 が無ければ winget 経由の自動導入を試みます。手作業でビルドする場合は、各ワークフローファイル（`.github/workflows/build-pix68k-*.yml`）の手順がそのまま使えます。所要時間の目安は、コンパイル自体が数分、初回は依存パッケージや MSYS2 の導入を含めて 10〜20 分程度です。

ビルド環境を片付けたいときは、Windows は `99-remove_build_env.bat`、macOS / Ubuntu は `99-remove_build_env.sh` を実行してください。ビルド成果物（`work/src` と `work/bin`）を削除し、Windows では MSYS2 本体のアンインストールも行います（確認しながら進みます）。macOS / Ubuntu で導入した依存パッケージ（SDL2 等）は他のソフトでも使う汎用ツールのため残します。不要な場合はスクリプト内のコメントに削除コマンドがあります。

なお、本家 pix68k はホスト版（macOS / Linux / Windows で動く SDL 版）のビルド済みバイナリを配布していません（Releases にあるのは Raspberry Pi 用ベアメタル版の zip と、コマンドライン版 pix68kcli です）。特に Windows 版については、本家の文書（docs/build-and-test.md）に「手元でビルドする人向けで、Windows 版はリリースに含めず、動作も保証しない」と明記されています。このリポジトリでもビルド済みバイナリを Release 等で再配布しませんので、入手したバイナリを他所へ再配布しないでください。

自分でビルドする場合や他の配布を使う場合：

- 本家 pix68k（macOS / Ubuntu 向け）: https://github.com/j3tm0t0/pix68k
- x68k-xvi 氏の fork（Windows 向けビルドを配布）: https://github.com/x68k-xvi/pix68k

## 2. CGROM.DAT

X68000 の CG ROM（フォント ROM）は無償公開されていないため、本物の `CGROM.DAT` はダウンロードできません。その代わり、セットアップ時に `work/rom/CGROM.DAT` が無い場合は、パブリックドメインの東雲フォント（efont プロジェクト配布）をダウンロードし、本物と同じレイアウトの代替フォント ROM を自動生成します。他人の配布物は同梱せず、フォントも生成物もキットには含まれません（都度ダウンロードと生成を行います）。

- 東雲フォント配布元: http://openlab.ring.gr.jp/efont/dist/shinonome/ （パブリックドメイン）
- Windows 10 では標準の tar が bzip2 形式を展開できないため、Windows 版の生成スクリプトは失敗時に Ubuntu のソースアーカイブ（gzip 形式、中身のフォントファイルは同一）から自動で取得し直します
- 代替 ROM の字形は実機のフォントとは異なります。実機から吸い出した `CGROM.DAT`（768KB）をお持ちの場合は `work/rom/` に置いてください。そちらが優先され、上書きされることはありません

なお IPL ROM はシャープ等の許諾による無償公開の対象で、スタートスクリプトが X68030 用の `IPLROM30.DAT` を自動取得します。配布元と許諾条件：

- X68000 LIBRARY「IPL-ROM」: http://retropc.net/x68000/software/sharp/x68bios/
- 許諾条件: http://retropc.net/x68000/software/sharp/license.htm

## 3. スタートスクリプト

前提：追加のインストールは原則不要です。Windows は PowerShell・curl・tar（いずれも Windows 10/11 標準）のみ、macOS と Ubuntu は標準搭載の Python 3 を使います。LZH の展開には Windows は OS 標準の tar がそのまま使えますが、macOS 標準の tar（bsdtar）では本キットの LZH を展開できないため、macOS では `lhasa` が必要です（`brew install lhasa`。`00-build_pix68k.sh` を先に実行していれば自動で入っています）。Ubuntu で展開ツールが無い場合も `lhasa` をインストールしてください（`sudo apt install lhasa`）。

- Windows：`01-start.bat` を実行
- macOS / Ubuntu：`./01-start.sh` を実行

スクリプトは次を自動で行います（再実行しても安全で、取得済みのファイルは再利用します）。

1. 必要なソフトウェアを公式の配布元からダウンロードする
   - Human68k 3.02（X68000 LIBRARY）: http://retropc.net/x68000/software/sharp/human302/
   - IPLROM30.DAT（X68000 LIBRARY）
   - CDDRV.SYS 0.09（Vector）: https://www.vector.co.jp/soft/dl/x68/hardware/se021968.html
   - CDC 1.10 / CDCLUN（TNB製作所）: https://tnb製作所.com/
2. 起動用 HDD イメージ `work/HD00_1024_CDDA.HDS`（40MB）を生成する。中身は Human68k 3.02 一式に、CD-ROM ドライバ CDDRV.SYS（SCSI ID 6 用に設定済み）、CD プレイヤー CDC、停止確認プログラム CDSTOP を組み込んだものです
3. 設定ファイル `work/pix68k.cfg`（機種 X68030、メモリ 4MB、HDD は SCSI ID 0、CD は SCSI ID 6）を生成し、`--config` で指定して pix68k を起動する。pix68k のメニューで設定を保存すると、このファイルに書き戻されます

CGROM.DAT が無い場合は代替フォント ROM が自動生成されます（上記2）。生成にも失敗した場合のみ、その旨を表示して止まります。

## 4. 起動後の操作

Human68k が起動し、コマンドプロンプトが出たら：

### CD-DA の再生

CD プレイヤー CDC を使います。CDC は標準で SCSI ID 6 のドライブを対象にします（このキットの設定と一致）。

```
CDC /L
```

曲目と演奏時間の一覧が表示されます。

```
CDC ALL
```

全曲を演奏します。テスト CD には 1kHz / 500Hz のテストトーン、左右チェック、アルペジオ、周波数スイープが入っています（収録内容は `cdda/TRACKS.txt` を参照）。`CDC` とだけ打つと現在の状態表示、`CDC 3` のように曲番号を指定するとその曲から演奏します。

音は pix68k の音声出力にそのままミックスされて出ます（実機の CD-ROM ドライブが本体とは別系統で音を出すのと同じ考え方です）。

### CD-DA の停止の確認

再生の停止が効くかどうかは、同梱の確認プログラム CDSTOP で試せます。HDD イメージのルートに入っているので、プロンプトで打つだけです。

```
CDSTOP
```

テスト CD の音が数秒鳴り、停止要求が自動で発行されて、結果が画面に表示されます。

- `RESULT: STOPPED` — 停止できています（停止要求の時点で音が切れます）
- `RESULT: STILL PLAYING` — 停止できていません（停止要求が成功と返っても鳴り続けます）

CDSTOP は、CD プレイヤーソフトが使う CD コントロールコール（CDDEV.SYS / CDDRV.SYS の窓口）経由で再生と停止を発行する小さな自作プログラムです。ソースは `cdstop/cdstop.c` にあります。CD ドライブが D: 以外の構成では `CDSTOP E:` のようにドライブを指定してください。

これは SX-Window 用 CD プレイヤー SXCDP の停止ボタンと同じ経路です。ドライバは停止要求を START STOP UNIT コマンドに変換し、実ドライブではその副作用で再生が終了します。SXCDP の動作確認には SX-Window 環境が必要なため、同じ経路だけを切り出して、プロンプトから試せるようにしたのが CDSTOP です。

### データ読み取りも確認したい場合（任意）

同梱の混合版ディスク `cdda/CD60_TEST_MIXED.CUE`（データトラック＋オーディオ 5 トラック）に差し替えると、CD-ROM としてのデータ読み取りも確認できます。`work/pix68k.cfg` の `cd=` の行をこの CUE シートに書き換えて再起動してください。CD-ROM ドライバ CDDRV.SYS が割り当てたドライブ（このキットの構成では D ドライブ。起動時の CDDRV.SYS のメッセージにも `(D:)` と表示されます）で：

```
D:
DIR
```

`README.TXT` が表示されれば、CD-ROM としての読み出しは正常です。`A:` で HDD に戻ります。なお混合版ではトラック 1 がデータのため、音声の再生はトラック 2 からになります（`CDC 2` や `CDC ALL` を使ってください）。

## 5. 自分の CD で試す

`work/pix68k.cfg` の `cd=` の行を、自分の CD イメージの CUE シートに書き換えます（パスは設定ファイルのあるフォルダからの相対で解釈されます）。対応する形式は次の通りです。

- 音楽 CD：1 本の WAV ファイル + CUE シート（Exact Audio Copy の「CD イメージをコピーし CUE シートを作成（無圧縮）」で作成したものが確実です）
- ゲーム等の CD：BIN（IMG）ファイル + CUE / CCD / CDM シート（イメージファイルとシートは同じ名前で並べます）

WAV は 44.1kHz / 16bit / ステレオの PCM である必要があります。ISO ファイル単体では音声トラックは再生できません。

## 6. うまくいかないとき

- **文字が表示されない**：CGROM.DAT が無い（代替生成が失敗した）、または場所が違います（`work/rom/CGROM.DAT`）
- **起動しない**：`work/rom/` に IPLROM30.DAT があるか確認してください（通常は自動取得されます）
- **CD ドライブが見えない**：CONFIG.SYS で CDDRV.SYS が読み込まれているか、CD の SCSI ID が 6 になっているか（`cd_id=6`）を確認してください
- **DIR はできるが音が出ない**：ドライバ側が CD-DA の再生コマンドに対応している必要があります。このキットの CDDRV.SYS は CD-DA 対応ですが、CD-DA は SCSI-2 対応機でのみ正常動作するとドライバの説明書にあります（このキットの X68030 構成は該当します）。`CDC /L` で曲目が出るのに無音の場合は、pix68k 側の音量とミキサー（Shift+F12）も確認してください

## 7. 入っているソフトウェアについて

- **CDDRV.SYS**（山崎 淳 氏、フリーソフトウェア）：計測技研 CDDEV.SYS の下位互換 CD-ROM ドライバで、CD-DA 再生に対応します
- **CDDEV.SYS**（計測技研）：本来の CD-DA 対応ドライバですが市販品のため、このキットでは取得・同梱していません。お持ちの場合は CDDRV.SYS と置き換えて使えます
- **CDC / CDCLUN**（TNB製作所、フリーソフトウェア）：CD プレイヤーと、多連装チェンジャー用の補助ツールです。単体のドライブでは CDCLUN は不要です
- **CDSTOP**（自作）：CD-DA の停止が効くかを確認する小さなプログラムです。実行ファイルとソース（`cdstop/`）を同梱し、HDD イメージのルートに組み込まれます
- **Human68k 3.02**：シャープ株式会社ほか権利者の許諾により無償公開されているものを取得しています。再配布の条件は許諾条件の文書に従ってください（HDD イメージ内にも LICENSE.TXT として収録してあります）
