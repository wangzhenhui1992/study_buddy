# 米粒的星灯桥

给一年级上学期的 100 秒数学拓展活动。米粒从 2 向右跳 3 格，再从 5 向左跳 2 格。桥上的刻度始终等距，起点不计步，落地后才点灯。孩子可以指着屏幕记步，再到「星灯邮路」完成六道题。配套「米粒的跳格地图」有三张导学卡和两道独立预习题。

## 家庭使用

在家长中心导入对应设备的一份 `.sbp`。两版均依赖随应用提供的 `sh-2026-g1s1-starter`，共用包 ID、知识点、题目与关卡进度，请勿重复安装。选一年级上学期和数学，在橡果森林岛或预习中心进入微课剧场，选「米粒的星灯桥」。

| 版本 | 输出文件 | 播放方式 |
| --- | --- | --- |
| Android 完整版 | `sh-2026-g1s1-cinema.sbp` | MP4、独立字幕、六页分镜图与配音、停顿题语音。设备解码不可用时可沿分镜继续。 |
| 浏览器轻量版 | `web/sh-2026-g1s1-cinema.sbp` | 六页分镜图、完整文字口播稿、拼音提示和同一组互动。朗读取决于设备本地中文语音可用性，关闭声音也能完成。 |

浏览器安装时数字资源会以 Base64 形式占用本地存储。轻量版不含 MP4 或 MP3，解包后约 524 KiB，仍受浏览器剩余空间限制。它采用 `storyboard_ready`，保留 Schema 要求的预定视频路径，所有图片均已就绪。完整版在 70 秒进入停顿题，绘本在第 4 页后进入同一道题。单独打开 MP4 时为连续播放，停顿和作答由应用实现。

## 制作与复核

从仓库根目录操作。复核环境使用 Python 3.12.14、Pillow 13.0.0（WebP 与 FreeType 支持）、FFmpeg / ffprobe 7.1.5（libx264、AAC、libmp3lame）、Node 24。先在新环境安装 `tools/content-kit` 锁定的依赖与 Pillow，已安装时可直接离线构建。

```sh
npm ci --prefix tools/content-kit
python3 -m pip install Pillow==13.0.0

out=/tmp/study-buddy-cinema
python3 -B -m unittest discover -s content/extensions/cinema -v
nice -n 6 python3 scripts/build-cinema-pack.py --out "$out"
nice -n 6 python3 scripts/build-cinema-pack.py --out "$out" --check
```

- `--storyboard` 仅写入并校验 `storyboard/` 内的制作台本。该中间目录含预定路径，不用于安装。
- `--web-only` 只生成轻量版。默认先生成轻量版，再用本地配音母带生成完整版。仅分发上表两份归档即可。
- 若需单独播放，视频在 `$out/sh-2026-g1s1-cinema/assets/video/u89_lantern_bridge.mp4`，UTF-8 WebVTT 字幕在同包的 `assets/subtitles/u89_lantern_bridge.vtt`。
- 构建会调用真实的 `content-kit validate`、`package`、`verify-sbp`，统一使用 `--packs-root content/packs`。归档沿用工具生成的逐文件 SHA-256，将生成时间和 ZIP 时间戳固定到内容版本日期后再验真。复核还会比较解包内容、检查配音和插图、完整解码视频、对照 18 处画面并检查各段语音。
- 同一环境用相同母带在两个目录分别构建，两个版本各自逐字节一致。替换 FFmpeg、Pillow、字体、系统库或处理器后请重新验收，编码结果可能改变。

### 验收观察点

`lesson.py` 定义 6 镜、36 条 WebVTT、知识点和关卡。`questions.py` 提供 5 种互动。`cutouts.py` 和 `stage.py` 用本地字体和手绘几何图形构造画面、步态、抛物线跳跃、叶片与灯笼动画。`film.py` 每秒渲染 24 帧，限制编码线程为 2。视频为 1280×720、H.264 Main 3.1、yuv420p、AAC-LC 单声道 48 kHz，目标约 −16 LUFS，无背景音乐。

- 0、15、30、47、64、70、86 秒均有关键帧。64 秒显示待解算式。70 秒停顿，孩子从 7 向左跳 3 格，选 B「4」。答对续播，依次点亮 6、5、4，86 秒进入方向口诀。
- 绘本逐页前进，在停顿题请求提示，试错后改正，再到口诀页结束。预习题和副本应能分别独立完成。
- 单测重新计算选项、排序和配对，检查拼音及字形、录音和字幕对应关系，还会故意修改测试归档，验证原始校验和能检测篡改。媒体复核不能代替家长或教师在实际设备上检查音量、触控和孩子的理解情况。

## 来源与使用范围

课程、台词、互动题和画面为本项目编写，角色取自本项目星光群岛设定。数学目录索引参考 [xiaoyang111222 的 cn-math-taxonomy](https://github.com/xiaoyang111222/cn-math-taxonomy)，许可为 [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/)。仅引用沪教数学目录草案中的 `cnm_p010`、`cnm_p011` 对应关系，练习与叙事独立创作。教材纸本待复核，`u89` 是内部编号。此版本供家庭、教学等非商业场景使用。再分发请保留来源、许可及改动说明，商业用途须另行核对授权。

画面用仓库自带 Noto Sans SC 与 Roboto Bold 字体栅格化。字体许可见 [Noto](../../../app/assets/fonts/Noto_LICENSE.txt) 和 [Roboto](../../../app/assets/fonts/Roboto_LICENSE.txt)。内容包不携带字体文件或语音模型。

### 配音母带

`narration.flac` 为本课原创讲解稿的中文合成语音，24 kHz 单声道，供本课构建与教学播放。采用 [Kokoro-82M-v1.1-zh](https://huggingface.co/hexgrad/Kokoro-82M-v1.1-zh) 的预设音色 5 和 [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) 在本地合成，两者均标示 Apache-2.0。使用的是预置音色，未采集或克隆儿童及用户语音。模型许可不代替教学索引或本项目其余内容的许可。

仅在改动解说时需要重新合成。下载 sherpa-onnx 的 [kokoro-multi-lang-v1_1 模型归档](https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_1.tar.bz2) 到本地并按归档附带的 LICENSE 使用，SHA-256 应为 `6875844c082121da6e448dcb1e7f22f579042589e48611907a7d4913e88bed62`。解压后将 `model` 指向含 `model.onnx` 和 `voices.bin` 的目录。

```sh
python3 -m pip install numpy==2.3.5 sherpa-onnx==1.13.8
model=/tmp/kokoro-multi-lang-v1_1
OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 nice -n 6 python3 -B content/extensions/cinema/voice.py \
  --model "$model" --out /tmp/study-buddy-voice
```

`voice.py` 在输出目录副本中调整「哪个」等字词的读音，逐句留出起止空间，用保调变速对齐字幕，再做两遍响度归一化。更换模型或调音时请使用新的输出目录，避免复用旧片段。语音合成结果可能变化，需逐句试听语气、声调、起音与数字，确认后更新母带和 `test_cinema.py` 中对应的母带、字幕校验值。
