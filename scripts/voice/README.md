# 制作离线点读语音

普通安装与构建直接使用 `app/assets/voice/`。此处的工具供维护者在课程台词、界面提示或读音发生变化时离线重制。输入仅限仓库内的声音文稿、随版分册与固定界面短句。不要使用孩子的录音、昵称或备份。

## 复核与制作

从仓库根目录操作。结构检查只需 Python 3.12 标准库。完整解码另需带 libopus 编解码器的 PyAV 与 NumPy。应用既不加载合成模型，也不依赖这些制作工具。

```bash
python3 -B -m unittest discover -s scripts/voice
python3 -B scripts/voice/bank.py --check
```

在专用虚拟环境安装以下制作工具。使用 FFmpeg 7.1.5，要求有 libopus 编码器。下载两个模型，核对归档 SHA-256 后解压。将两个路径分别指向包含 `model.onnx` 与 `voices.bin` 的目录。

| 用途 | 归档 | SHA-256 |
|---|---|---|
| 中文与中英混读 | [kokoro-multi-lang-v1_1](https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_1.tar.bz2) | `6875844c082121da6e448dcb1e7f22f579042589e48611907a7d4913e88bed62` |
| 独立英语示范 | [kokoro-multi-lang-v1_0](https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_0.tar.bz2) | `554078e536e7f426be00f3bda601307dbc26b3baa3607af962abe61fe167c25c` |

```bash
python3 -m pip install numpy==2.3.5 sherpa-onnx==1.13.8 av==16.1.0
model=/tmp/kokoro-multi-lang-v1_1
english=/tmp/kokoro-multi-lang-v1_0
work=$(mktemp -d)
python3 -Bu scripts/voice/render.py --model "$model" --english-model "$english" --cache "$work/masters" --workers 4
python3 -Bu scripts/voice/bank.py --build "$work/masters" --out "$work/voice" --decode --workers 4
python3 -B scripts/voice/bank.py --out "$work/voice" --check
```

在完整生产前可给第一条制作命令加 `--limit 30` 试听。重复运行可续做，保留同一个 `work`。替换模型、音色、字典或语速时使用新的工作目录并更新缓存版本。不要合并不同批次的索引与语音块。核对听感、体积与实机播放后，将验证好的整个 `voice` 目录替换进资源树，然后运行以下检查。

```bash
python3 -B scripts/voice/bank.py --check --decode
python3 -B -m unittest discover -s scripts/voice
(cd app && flutter test --no-pub test/data/bundled_voice_bank_test.dart)
```

## 文件约定

- `catalog.py` 读取启航包、五个内置分册和选装样课《米粒的星灯桥》的同源文稿，用语种、语速、去掉两端空白的原文组成查询键。提示与反馈文字完全相同时可以共用提示录音。纯文本或同编号外部材料不会模糊命中。
- `pronounce.py` 仅在合成时展开数字、时间、数学符号、拼音和音标。对「量教室的长」「每行」「往后数」等容易误读的地方，用同音字提示合成器读音。显示文稿、判分、课程 ID 与备份不动。这些规则只针对本次校对的文稿。新符号与专有多音字需要增加用例并抽听。
- `render.py` 在缓存目录写独立的发音词典与符号表。中文及中英混读选 v1.1 的音色 5。独立英语示范选 v1.0 的美式英语发音表，一至两个词用音色 2，完整长句用音色 3，可加 `--english-only` 单独制作。依据归一化结果选读法，以便正确处理标成英语的算式。裁剪首尾静音并限制峰值。缓存名由规范读法、速度和制作版本决定。制作用母带是更高码率的单声道 Ogg Opus。
- `bank.py` 将成品编码成短小的单声道 Ogg Opus。每段自带完整容器。按母带键首字节分到 `00.bin` 至 `ff.bin`。应用按需加载，缓存有限个语音块。精确定位后检查长度和内容指纹，再交给本地播放器。
- `index.bin` 的前 40 字节为 `SBV1`、32 位条数与表体的 SHA-256。其后按 32 字节查询键升序排列，每行 60 字节。各行包含查询键、块号、块内起点、音频长度和音频 SHA-256 前 16 字节。三个整数均为 32 位小端。查询键为 `SHA-256(UTF-8(locale + "\n" + speed + "\n" + text.trim()))`。
- `--check` 从输入重新推导所有预期键、块序和复用关系，检查错配、缺项、越界、截断、尾部多余数据与指纹。`--decode` 用 libopus 检查格式、声道、包时间戳是否连续、解码采样数是否与末页记录精确一致，以及时长和均方根电平。自动检查无法判断所有字词的读音，合成、模型或编码依赖变动后仍要按年级抽听。

## 来源与许可

文字及教学内容的来源与非商业使用条件见[分册说明](../../content/extensions/README.md)。沿用[微课制作](../../content/extensions/cinema/README.md)的本地 [Kokoro-82M-v1.1-zh](https://huggingface.co/hexgrad/Kokoro-82M-v1.1-zh) 与 [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)，另用 [Kokoro-82M v1.0](https://huggingface.co/hexgrad/Kokoro-82M) 制作英语样音，均标注 Apache-2.0。预设合成音色未使用家庭成员的声音。模型归档中词典、eSpeak NG 数据和运行工具按各自附带许可使用。编码与复核用 [FFmpeg](https://ffmpeg.org/legal.html)、[libopus](https://opus-codec.org/license/)、[PyAV](https://github.com/PyAV-Org/PyAV) 与 [NumPy](https://numpy.org/doc/stable/license.html)。应用包含合成结果、查询表与来源说明，不分发这些制作工具、模型或字典。
