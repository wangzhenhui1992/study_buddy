import '../pack_models/story_models.dart';

/// Thrown when a declarative story chapter contains a broken node transition,
/// missing entry/target node, unknown choice ID, or cycle.
class StoryGraphException implements Exception {
  const StoryGraphException(
    this.message, {
    required this.storyId,
    this.nodeId,
  });

  final String message;
  final String storyId;
  final String? nodeId;

  @override
  String toString() => nodeId == null
      ? 'StoryGraphException ($storyId): $message'
      : 'StoryGraphException ($storyId @ $nodeId): $message';
}

/// Immutable summary produced when a story chapter reaches completion.
class StoryCompletionSummary {
  const StoryCompletionSummary({
    required this.storyId,
    required this.totalBondDelta,
    required this.rewardIds,
    required this.selectedChoiceIds,
    required this.visitedNodeIds,
    this.storybookPage,
  });

  final String storyId;
  final int totalBondDelta;
  final List<String> rewardIds;
  final List<String> selectedChoiceIds;
  final List<String> visitedNodeIds;
  final StorybookPage? storybookPage;
}

/// Immutable snapshot of an in-progress or completed branching story walkthrough.
class StoryPlayerState {
  const StoryPlayerState({
    required this.chapter,
    required this.currentNode,
    required this.visitedNodeIds,
    required this.selectedChoiceIds,
    required this.accumulatedBondDelta,
    required this.collectedRewardIds,
    required this.isCompleted,
    this.completionSummary,
  });

  final StoryChapter chapter;
  final StoryNode currentNode;
  final List<String> visitedNodeIds;
  final List<String> selectedChoiceIds;
  final int accumulatedBondDelta;
  final List<String> collectedRewardIds;
  final bool isCompleted;
  final StoryCompletionSummary? completionSummary;

  bool get isAtEndingNode => currentNode.isEnding;
  bool get hasChoices => currentNode.hasChoices;
  int get stepIndex => visitedNodeIds.length;
}

/// Pure-Dart offline DAG branching story player state machine.
class StoryPlayerFsm {
  const StoryPlayerFsm();

  /// Initializes a new immutable [StoryPlayerState] at `chapter.entryNodeId`.
  StoryPlayerState start(StoryChapter chapter) {
    final nodesById = _indexNodes(chapter);
    final entry = nodesById[chapter.entryNodeId];
    if (entry == null) {
      throw StoryGraphException(
        'Missing entry_node_id "${chapter.entryNodeId}"',
        storyId: chapter.storyId,
      );
    }

    return StoryPlayerState(
      chapter: chapter,
      currentNode: entry,
      visitedNodeIds: List<String>.unmodifiable(<String>[entry.nodeId]),
      selectedChoiceIds: const <String>[],
      accumulatedBondDelta: 0,
      collectedRewardIds: List<String>.unmodifiable(
        _mergeUnique(const <String>[], entry.rewardIds),
      ),
      isCompleted: false,
    );
  }

  /// Advances a linear node (`next_node_id`) or finalizes an ending node
  /// (`is_ending == true`).
  StoryPlayerState advance(StoryPlayerState state) {
    if (state.isCompleted) {
      return state;
    }

    final current = state.currentNode;
    if (current.isEnding) {
      final summary = StoryCompletionSummary(
        storyId: state.chapter.storyId,
        totalBondDelta: state.accumulatedBondDelta,
        rewardIds: state.collectedRewardIds,
        selectedChoiceIds: state.selectedChoiceIds,
        visitedNodeIds: state.visitedNodeIds,
        storybookPage: state.chapter.storybookPage,
      );
      return StoryPlayerState(
        chapter: state.chapter,
        currentNode: current,
        visitedNodeIds: state.visitedNodeIds,
        selectedChoiceIds: state.selectedChoiceIds,
        accumulatedBondDelta: state.accumulatedBondDelta,
        collectedRewardIds: state.collectedRewardIds,
        isCompleted: true,
        completionSummary: summary,
      );
    }

    if (current.hasChoices) {
      throw StoryGraphException(
        'Node "${current.nodeId}" requires selectChoice() instead of advance()',
        storyId: state.chapter.storyId,
        nodeId: current.nodeId,
      );
    }

    final targetId = current.nextNodeId;
    if (targetId == null || targetId.isEmpty) {
      throw StoryGraphException(
        'Non-ending node "${current.nodeId}" has neither choices nor next_node_id',
        storyId: state.chapter.storyId,
        nodeId: current.nodeId,
      );
    }

    return _transitionTo(
      state: state,
      targetNodeId: targetId,
      bondDelta: 0,
      choiceId: null,
    );
  }

  /// Applies a player choice on a branching node, accumulating `bond_delta`
  /// (non-negative) and moving to `choice.nextNodeId`.
  StoryPlayerState selectChoice(StoryPlayerState state, String choiceId) {
    if (state.isCompleted) {
      return state;
    }

    final current = state.currentNode;
    StoryChoice? picked;
    for (final choice in current.choices) {
      if (choice.choiceId == choiceId) {
        picked = choice;
        break;
      }
    }
    if (picked == null) {
      throw StoryGraphException(
        'Choice "$choiceId" not found on node "${current.nodeId}"',
        storyId: state.chapter.storyId,
        nodeId: current.nodeId,
      );
    }

    final effectiveBond = picked.bondDelta < 0 ? 0 : picked.bondDelta;
    return _transitionTo(
      state: state,
      targetNodeId: picked.nextNodeId,
      bondDelta: effectiveBond,
      choiceId: picked.choiceId,
    );
  }

  /// Validates the full chapter graph up-front for cycles, dangling pointers,
  /// and dead ends (every reachable path must terminate at `is_ending: true`).
  void validateGraph(StoryChapter chapter) {
    final nodesById = _indexNodes(chapter);
    if (!nodesById.containsKey(chapter.entryNodeId)) {
      throw StoryGraphException(
        'Missing entry_node_id "${chapter.entryNodeId}"',
        storyId: chapter.storyId,
      );
    }

    final visiting = <String>{};
    final validated = <String>{};

    void dfs(String nodeId) {
      if (validated.contains(nodeId)) {
        return;
      }
      if (!visiting.add(nodeId)) {
        throw StoryGraphException(
          'Cycle detected involving node "$nodeId"',
          storyId: chapter.storyId,
          nodeId: nodeId,
        );
      }

      final node = nodesById[nodeId];
      if (node == null) {
        throw StoryGraphException(
          'Dangling transition target "$nodeId"',
          storyId: chapter.storyId,
          nodeId: nodeId,
        );
      }

      if (!node.isEnding) {
        final targets = <String>[
          if (node.choices.isNotEmpty)
            ...node.choices.map((c) => c.nextNodeId)
          else if (node.nextNodeId != null)
            node.nextNodeId!,
        ];
        if (targets.isEmpty) {
          throw StoryGraphException(
            'Non-ending node "$nodeId" has no outgoing transition',
            storyId: chapter.storyId,
            nodeId: nodeId,
          );
        }
        for (final nextId in targets) {
          if (!nodesById.containsKey(nextId)) {
            throw StoryGraphException(
              'Dangling transition "$nodeId" -> "$nextId"',
              storyId: chapter.storyId,
              nodeId: nodeId,
            );
          }
          dfs(nextId);
        }
      }

      visiting.remove(nodeId);
      validated.add(nodeId);
    }

    dfs(chapter.entryNodeId);
  }

  StoryPlayerState _transitionTo({
    required StoryPlayerState state,
    required String targetNodeId,
    required int bondDelta,
    required String? choiceId,
  }) {
    final nodesById = _indexNodes(state.chapter);
    final nextNode = nodesById[targetNodeId];
    if (nextNode == null) {
      throw StoryGraphException(
        'Dangling transition target "$targetNodeId"',
        storyId: state.chapter.storyId,
        nodeId: state.currentNode.nodeId,
      );
    }

    if (state.visitedNodeIds.contains(targetNodeId)) {
      throw StoryGraphException(
        'Cycle detected transitioning to already-visited node "$targetNodeId"',
        storyId: state.chapter.storyId,
        nodeId: state.currentNode.nodeId,
      );
    }

    return StoryPlayerState(
      chapter: state.chapter,
      currentNode: nextNode,
      visitedNodeIds: List<String>.unmodifiable(<String>[
        ...state.visitedNodeIds,
        nextNode.nodeId,
      ]),
      selectedChoiceIds: choiceId == null
          ? state.selectedChoiceIds
          : List<String>.unmodifiable(<String>[
              ...state.selectedChoiceIds,
              choiceId,
            ]),
      accumulatedBondDelta: state.accumulatedBondDelta + bondDelta,
      collectedRewardIds: List<String>.unmodifiable(
        _mergeUnique(state.collectedRewardIds, nextNode.rewardIds),
      ),
      isCompleted: false,
    );
  }

  Map<String, StoryNode> _indexNodes(StoryChapter chapter) {
    final map = <String, StoryNode>{};
    for (final node in chapter.nodes) {
      if (map.containsKey(node.nodeId)) {
        throw StoryGraphException(
          'Duplicate node_id "${node.nodeId}"',
          storyId: chapter.storyId,
          nodeId: node.nodeId,
        );
      }
      map[node.nodeId] = node;
    }
    return map;
  }

  List<String> _mergeUnique(List<String> existing, List<String> additions) {
    if (additions.isEmpty) {
      return existing;
    }
    final result = List<String>.from(existing);
    for (final id in additions) {
      if (!result.contains(id)) {
        result.add(id);
      }
    }
    return result;
  }
}
