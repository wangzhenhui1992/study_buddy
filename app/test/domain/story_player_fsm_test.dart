import 'package:flutter_test/flutter_test.dart';
import 'package:study_buddy/content_engine/content_engine.dart';
import 'package:study_buddy/domain/pack_models/pack_models.dart';
import 'package:study_buddy/domain/story/story_player_fsm.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fsm = StoryPlayerFsm();
  late LoadedContentPack starterPack;

  setUpAll(() async {
    final repo = PackRepository(assetSource: FlutterPackAssetSource());
    starterPack = await repo.loadBuiltinPack();
  });

  group('StoryPlayerFsm', () {
    test('validates all 4 starter pack story chapters as clean DAGs', () {
      expect(starterPack.stories, hasLength(4));
      for (final story in starterPack.stories) {
        expect(() => fsm.validateGraph(story), returnsNormally);
      }
    });

    test(
        'walks both branches of sty.g1s1.acorn_opening with distinct bond deltas and converges on ending',
        () {
      final chapter = starterPack.storiesById['sty.g1s1.acorn_opening']!;

      // Branch A: ch_wave (bond_delta = 10) -> open_03a -> open_04
      var stateA = fsm.start(chapter);
      expect(stateA.currentNode.nodeId, 'open_01');
      expect(stateA.isCompleted, isFalse);

      stateA = fsm.advance(stateA);
      expect(stateA.currentNode.nodeId, 'open_02');
      expect(stateA.hasChoices, isTrue);

      // Calling advance() directly on a choice node must throw StoryGraphException.
      expect(() => fsm.advance(stateA), throwsA(isA<StoryGraphException>()));

      stateA = fsm.selectChoice(stateA, 'ch_wave');
      expect(stateA.currentNode.nodeId, 'open_03a');
      expect(stateA.accumulatedBondDelta, 10);

      stateA = fsm.advance(stateA);
      expect(stateA.currentNode.nodeId, 'open_04');
      expect(stateA.isAtEndingNode, isTrue);
      expect(stateA.isCompleted, isFalse);

      stateA = fsm.advance(stateA);
      expect(stateA.isCompleted, isTrue);
      expect(stateA.completionSummary, isNotNull);
      expect(stateA.completionSummary!.totalBondDelta, 10);
      expect(
        stateA.completionSummary!.rewardIds,
        <String>['rew.pet_snack.honey_pinecone'],
      );
      expect(
        stateA.completionSummary!.storybookPage?.pageId,
        'pg.g1s1.acorn_arrival',
      );
      expect(
        stateA.completionSummary!.visitedNodeIds,
        <String>['open_01', 'open_02', 'open_03a', 'open_04'],
      );
      expect(stateA.completionSummary!.selectedChoiceIds, <String>['ch_wave']);

      // Branch B: ch_pat (bond_delta = 15) -> open_03b -> open_04
      var stateB = fsm.start(chapter);
      stateB = fsm.advance(stateB);
      stateB = fsm.selectChoice(stateB, 'ch_pat');
      expect(stateB.currentNode.nodeId, 'open_03b');
      expect(stateB.accumulatedBondDelta, 15);

      stateB = fsm.advance(stateB);
      expect(stateB.currentNode.nodeId, 'open_04');
      stateB = fsm.advance(stateB);
      expect(stateB.isCompleted, isTrue);
      expect(stateB.completionSummary!.totalBondDelta, 15);
      expect(
        stateB.completionSummary!.rewardIds,
        <String>['rew.pet_snack.honey_pinecone'],
      );
      expect(
        stateB.completionSummary!.storybookPage?.pageId,
        'pg.g1s1.acorn_arrival',
      );
      expect(
        stateB.completionSummary!.visitedNodeIds,
        <String>['open_01', 'open_02', 'open_03b', 'open_04'],
      );
    });

    test('throws StoryGraphException on dangling next_node_id', () {
      const broken = StoryChapter(
        storyId: 'sty.test.dangling',
        islandId: 'isl.g1.acorn_forest',
        title: '断链测试',
        triggerType: 'unit_intro',
        entryNodeId: 'n1',
        nodes: <StoryNode>[
          StoryNode(
            nodeId: 'n1',
            speakerType: 'narrator',
            speakerName: '旁白',
            expression: CompanionExpression.idle,
            text: '一步跳到不存在的节点',
            voiceScript: VoiceScript(text: '测试', locale: 'zh-CN'),
            nextNodeId: 'missing_node',
          ),
        ],
      );

      final state = fsm.start(broken);
      expect(() => fsm.advance(state), throwsA(isA<StoryGraphException>()));
      expect(() => fsm.validateGraph(broken), throwsA(isA<StoryGraphException>()));
    });

    test('throws StoryGraphException on cyclic story graph', () {
      const cyclic = StoryChapter(
        storyId: 'sty.test.cycle',
        islandId: 'isl.g1.acorn_forest',
        title: '环路测试',
        triggerType: 'unit_intro',
        entryNodeId: 'n1',
        nodes: <StoryNode>[
          StoryNode(
            nodeId: 'n1',
            speakerType: 'narrator',
            speakerName: '旁白',
            expression: CompanionExpression.idle,
            text: '节点一',
            voiceScript: VoiceScript(text: '节点一', locale: 'zh-CN'),
            nextNodeId: 'n2',
          ),
          StoryNode(
            nodeId: 'n2',
            speakerType: 'narrator',
            speakerName: '旁白',
            expression: CompanionExpression.idle,
            text: '节点二回到节点一',
            voiceScript: VoiceScript(text: '节点二', locale: 'zh-CN'),
            nextNodeId: 'n1',
          ),
        ],
      );

      var state = fsm.start(cyclic);
      state = fsm.advance(state);
      expect(state.currentNode.nodeId, 'n2');
      expect(() => fsm.advance(state), throwsA(isA<StoryGraphException>()));
      expect(() => fsm.validateGraph(cyclic), throwsA(isA<StoryGraphException>()));
    });

    test('handles sty.g1s1.forest_bridge_pre cleanly without storybook page', () {
      final chapter = starterPack.storiesById['sty.g1s1.forest_bridge_pre']!;
      var state = fsm.start(chapter);
      state = fsm.selectChoice(state, 'ch_ready_calm');
      expect(state.currentNode.nodeId, 'br_02');
      expect(state.isAtEndingNode, isTrue);

      state = fsm.advance(state);
      expect(state.isCompleted, isTrue);
      expect(state.completionSummary!.totalBondDelta, 10);
      expect(state.completionSummary!.rewardIds, isEmpty);
      expect(state.completionSummary!.storybookPage, isNull);
    });
  });
}
