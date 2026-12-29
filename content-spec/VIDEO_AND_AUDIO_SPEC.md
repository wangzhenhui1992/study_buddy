# 离线微课视频与儿童音频生产标准

本规范与 `schemas/video-lesson.schema.json` 配套，定义如何由 **Codex / Antigravity** 及配套多媒体工具生产适合 6–11 岁儿童、100% 离线播放的微课视频与配音资产。

---

## 1. 微课定位与节奏原则

Study Buddy 中的微课视频不是“录屏讲 30 分钟网课”，而是 **60–180 秒的动画互动微冒险**，用于预习导入、重难点突破、错题回看与综合素养科普。

### 标准 4 拍结构（`beat_type`）
1. **引入悬念（`hook`，10–20 秒）**：伙伴遇到一个生活化小难题（“小狐狸米粒有 7 颗松果，又捡了 5 颗，篮子装得下吗？”），瞬间吸引注意力。
2. **核心演示（`concept_demo` / `worked_example`，35–80 秒）**：用可视化道具（积木、小棒、拼音泡泡、情景动画）一步步演出来，绝不堆砌抽象公式与大段文字。
3. **互动暂停小问（`pause_check`，15–25 秒，强烈推荐）**：视频播到关键处自动暂停，弹出 1 道关联 `pause_question_id` 的轻量互动题，孩子答完后再继续播放，避免“光看视频不动脑”。
4. **口诀收尾（`summary_chant`，10–20 秒）**：用一句朗朗上口的小口诀收束，伙伴鼓励孩子马上进入副本实战！

---

## 2. 5 阶段流水线状态（`production_status`）

为支持 Codex 与 Antigravity 分工协作，视频生产拆分为 5 个可独立验收的阶段：

| 阶段 | 含义 | 可由谁完成 | 应用端表现 |
|---|---|---|---|
| `draft_script` | 初版口播稿与知识大纲 | Codex / Antigravity | 仅作草稿，不向儿童展示 |
| `storyboard_ready` | 完整分镜 JSON（时间轴、屏幕短字、口播稿、生图提示词、暂停题 ID 均通过 Schema 校验） | Codex / Antigravity | **可开启“有声分镜幻灯片”降级模式**（图文+TTS） |
| `assets_generated` | 全部场景关键帧图片（WebP）与配音音频（MP3/Opus）已生成落盘 | Antigravity（图像/TTS 工具）或外部生成脚本 | 有声绘本幻灯片高清可用 |
| `rendered` | 已合成为离线 MP4 视频与 `.vtt` 字幕，符合下方编码规格 | FFmpeg / Remotion / 视频生成工具 | 原生播放器离线流畅播放 |
| `verified` | 已核验音画同步、字幕无错别字、体积达标、儿童观看无惊吓/闪烁 | 人工 / 交叉审阅 Agent | 可打包进 `.sbp` 正式分发 |

> **关键设计**：当 `fallback_slideshow_ready: true` 时，即便某个知识点尚未完成 MP4 渲染，引擎也可以直接读取 `scenes[]` 的画面（或占位插画）+ `narration` 语音 + `pause_question_id` 呈现互动微课，极大加快内容库冷启动速度！

---

## 3. 画面、文字与安全硬标准

- **画面比例**：固定 `16:9`（适配安卓平板横屏播放）。
- **低文字密度**：每屏 `on_screen_text` 硬上限 **24 字符**（1–2 年级强烈建议 **<= 12 个汉字**，字大清晰、高对比度）。
- **视觉护眼规范**：温暖柔和绘本配色（低饱和奶油/森林/星空色系），禁止高频率闪烁画面、刺耳音效或恐怖元素。
- **风格一致性**：同一套微课应在 `style_guide` 中固定 `art_style`、`host_companion_id` 与 `voice_persona`，避免相邻分镜画风突变。
- **路径安全**：`video_path`、`poster_path`、`subtitle_vtt_path` 及场景 `frame_asset` 必须为包内 `assets/...` 相对路径，严禁外部 URL。

---

## 4. 离线视频与音频编码规格

为确保主流及入门级安卓平板流畅硬解、同时控制内容包体积：

### 视频封装（`.mp4`）
- **视频编码**：H.264 (`libx264`, Profile `Main` / `Baseline`, Pixel Format `yuv420p`, `-movflags +faststart`)
- **分辨率与帧率**：推荐 `1280x720` @ `30fps`（或 `24fps` 动画帧率）
- **音频编码**：AAC-LC, `44.1kHz` 或 `48kHz`, Stereo/Mono, `96–128kbps`
- **体积上限**：单节 2 分钟微课 `<= 15 MB`（`encoding_profile.max_size_mb`）

### 独立题目/导学配音（`.mp3` / `.opus`）
- 推荐 `MP3`（`64–96kbps`, Mono, `24kHz/44.1kHz`）或 `Opus`（`32–48kbps`），响度统一归一化到约 `-16 LUFS`。
- 低年级语速偏慢清晰（约 150–170 字/分钟），英语单词慢速示范后可附正常语速复读一遍。

### 字幕文件（`.vtt`）
- 采用标准 UTF-8 WebVTT 格式，与 `scenes[].start_sec` 和 `duration_sec` 对齐；低年级单行字幕尽量短于 14 字，方便跟读。
