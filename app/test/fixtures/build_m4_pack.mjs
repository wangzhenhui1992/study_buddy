// Run the real validator and packager against a temporary, independent unit.
// Keep the starter fixture read-only. Shared characters and rewards come
// from a declared dependency, just as they do for a family-installed pack.
import { execFileSync } from 'node:child_process';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../../../', import.meta.url));
const output = resolve(process.argv[2]);
const workspace = join(output, 'source');
const starter = 'sh-2026-g1s1-starter';
const pack = 'sh-2026-m4-fixture';
const packsRoot = join(root, 'content/packs');
const read = file => JSON.parse(readFileSync(join(packsRoot, starter, file), 'utf8'));
const manifest = read('pack.manifest.json');
const get = section => read(manifest.files[section][0]);
const write = (file, value) => {
  const path = join(workspace, file);
  mkdirSync(dirname(path), { recursive: true });
  const fixture = { ...value, pack_id: pack };
  writeFileSync(path, JSON.stringify(fixture)
    .replaceAll('.math.u01', '.math.u88')
    .replaceAll('isl.g1.acorn_forest', 'isl.g1.lantern_bay'));
};

const curriculum = read(manifest.files.curriculum);
curriculum.units = [curriculum.units[0]];
curriculum.units[0].title = '灯塔小岛上的加法';
write('curriculum.json', curriculum);
const questions = get('questions');
const videos = get('videos');
const video = videos.videos[0];
video.title = '灯塔湾的数字灯';
const questionId = video.scenes.find(scene => scene.pause_question_id).pause_question_id;
questions.questions = questions.questions.filter(q => q.question_id === questionId);
write(manifest.files.questions[0], questions);
write(manifest.files.videos[0], videos);

const dungeons = get('dungeons');
const dungeon = dungeons.dungeons[0];
dungeon.title = '灯塔栈桥';
dungeon.challenge_source.question_ids = [questionId];
dungeon.map_node.x_pct = 50;
delete dungeon.map_node.connected_dungeon_ids;
delete dungeon.story_triggers;
delete dungeon.preview_material_ids;
dungeons.dungeons = [dungeon];
write(manifest.files.dungeons[0], dungeons);
const stories = get('stories');
stories.islands[0].title = '灯塔湾';
stories.islands[0].theme_color = '#227C9D';
stories.stories = [{
  story_id: 'sty.g1s1.lantern_bay',
  island_id: stories.islands[0].island_id,
  title: '湾边的灯',
  trigger_type: 'unit_intro',
  trigger_target_id: dungeon.unit_id,
  entry_node_id: 'welcome',
  nodes: [{
    node_id: 'welcome', speaker_type: 'narrator', speaker_name: '旁白',
    expression: 'happy', text: '一起点亮灯塔吧！', is_ending: true,
    voice_script: {text: '一起点亮灯塔吧！', locale: 'zh-CN', audio_status: 'tts_only'}
  }]
}];
write(manifest.files.stories[0], stories);
Object.assign(manifest, {
  title: '灯塔湾探险包', description: '交接验收使用的离线微课和副本。',
  subjects: ['math'], dependencies: [starter],
  textbook_editions: manifest.textbook_editions.filter(t => t.subject === 'math'),
});
Object.assign(manifest.files, { materials: [], gamification: [], shop_forge: [] });
write('pack.manifest.json', manifest);

const cli = join(root, 'tools/content-kit/bin/content-kit.mjs');
const archive = join(output, 'bay.sbp');
for (const args of [['package', workspace, '--out', archive], ['verify-sbp', archive]]) {
  execFileSync(process.execPath, [cli, ...args, '--packs-root', packsRoot], { stdio: 'inherit' });
}
