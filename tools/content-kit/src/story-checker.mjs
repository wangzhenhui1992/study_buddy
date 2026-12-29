import { makeDiagnostic } from './utils.mjs';

function getOutgoingTargets(node) {
  const targets = [];
  if (typeof node.next_node_id === 'string' && node.next_node_id.length > 0) {
    targets.push({ targetId: node.next_node_id, choiceId: null });
  }
  if (Array.isArray(node.choices)) {
    for (const ch of node.choices) {
      if (typeof ch?.next_node_id === 'string' && ch.next_node_id.length > 0) {
        targets.push({ targetId: ch.next_node_id, choiceId: ch.choice_id || null });
      }
    }
  }
  return targets;
}

/**
 * Verify branching story dialogue graphs in `stories/*.json`:
 * 1) Unique node_ids and choice_ids within each story
 * 2) entry_node_id exists
 * 3) All next_node_id and choices[].next_node_id targets exist
 * 4) No cycles reachable from entry_node_id (strict DAG, zero infinite loops)
 * 5) Every reachable node can reach an `is_ending: true` terminal node
 * 6) Unreachable orphan nodes produce UNREACHABLE_STORY_NODE warnings
 */
export function checkStories(bundle) {
  const errors = [];
  const warnings = [];

  for (const doc of bundle.stories || []) {
    const file = doc.file;
    const stories = Array.isArray(doc.data?.stories) ? doc.data.stories : [];

    for (const story of stories) {
      const storyId = story.story_id || '<unknown_story>';
      const nodes = Array.isArray(story.nodes) ? story.nodes : [];
      const nodeMap = new Map();

      // 1. Unique node_id & choice_id checks
      for (const node of nodes) {
        const nid = node?.node_id;
        if (!nid) continue;
        if (nodeMap.has(nid)) {
          errors.push(
            makeDiagnostic(
              'DUPLICATE_STORY_NODE',
              `Story "${storyId}" defines duplicate node_id "${nid}"`,
              { file, entityId: storyId, nodeId: nid },
            ),
          );
          continue;
        }
        nodeMap.set(nid, node);

        if (Array.isArray(node.choices)) {
          const seenChoices = new Set();
          for (const ch of node.choices) {
            if (!ch?.choice_id) continue;
            if (seenChoices.has(ch.choice_id)) {
              errors.push(
                makeDiagnostic(
                  'DUPLICATE_STORY_CHOICE',
                  `Story "${storyId}" node "${nid}" has duplicate choice_id "${ch.choice_id}"`,
                  { file, entityId: storyId, nodeId: nid, choiceId: ch.choice_id },
                ),
              );
            } else {
              seenChoices.add(ch.choice_id);
            }
          }
        }
      }

      // 2. Validate all target references on every node & reject ending nodes with outgoing edges
      for (const node of nodes) {
        const nid = node?.node_id;
        if (!nid) continue;
        const outgoing = getOutgoingTargets(node);
        if (node.is_ending === true && outgoing.length > 0) {
          errors.push(
            makeDiagnostic(
              'STORY_ENDING_HAS_OUTGOING',
              `Story "${storyId}" ending node "${nid}" (is_ending=true) must not also define next_node_id or choices`,
              { file, entityId: storyId, nodeId: nid },
            ),
          );
        }
        for (const edge of outgoing) {
          if (!nodeMap.has(edge.targetId)) {
            errors.push(
              makeDiagnostic(
                'DANGLING_STORY_NODE',
                `Story "${storyId}" node "${nid}"${edge.choiceId ? ` choice "${edge.choiceId}"` : ''} references missing target node "${edge.targetId}"`,
                {
                  file,
                  entityId: storyId,
                  nodeId: nid,
                  targetNodeId: edge.targetId,
                  ...(edge.choiceId ? { choiceId: edge.choiceId } : {}),
                },
              ),
            );
          }
        }
      }

      // 3. Entry node existence
      const entryId = story.entry_node_id;
      if (!entryId || !nodeMap.has(entryId)) {
        errors.push(
          makeDiagnostic(
            'MISSING_STORY_ENTRY',
            `Story "${storyId}" entry_node_id "${String(entryId)}" does not exist in nodes[]`,
            { file, entityId: storyId, nodeId: entryId || null },
          ),
        );
        continue;
      }

      // 4. Reachability + cycle detection via 3-color DFS (0=unvisited, 1=visiting, 2=visited)
      const color = new Map();
      const reachable = new Set();
      const reportedCycles = new Set();

      const dfs = (currentId) => {
        color.set(currentId, 1);
        reachable.add(currentId);
        const node = nodeMap.get(currentId);
        const outgoing = getOutgoingTargets(node);

        for (const { targetId } of outgoing) {
          if (!nodeMap.has(targetId)) continue;
          const targetColor = color.get(targetId) || 0;
          if (targetColor === 1) {
            const cycleKey = `${currentId}->${targetId}`;
            if (!reportedCycles.has(cycleKey)) {
              reportedCycles.add(cycleKey);
              errors.push(
                makeDiagnostic(
                  'STORY_CYCLE_DETECTED',
                  `Story "${storyId}" contains a cycle from node "${currentId}" back to "${targetId}"`,
                  { file, entityId: storyId, nodeId: currentId, targetNodeId: targetId },
                ),
              );
            }
          } else if (targetColor === 0) {
            dfs(targetId);
          }
        }

        color.set(currentId, 2);
      };

      dfs(entryId);

      // 5. Unreachable orphan node warnings
      for (const node of nodes) {
        const nid = node?.node_id;
        if (nid && !reachable.has(nid)) {
          warnings.push(
            makeDiagnostic(
              'UNREACHABLE_STORY_NODE',
              `Story "${storyId}" node "${nid}" is unreachable from entry_node_id "${entryId}"`,
              { file, entityId: storyId, nodeId: nid },
            ),
          );
        }
      }

      // 6. Reverse BFS: every reachable node must have a path to an is_ending=true node
      const reverseAdj = new Map();
      for (const nid of reachable) {
        reverseAdj.set(nid, []);
      }
      const endingQueue = [];
      const canReachEnding = new Set();

      for (const nid of reachable) {
        const node = nodeMap.get(nid);
        if (node.is_ending === true) {
          canReachEnding.add(nid);
          endingQueue.push(nid);
        }
        for (const { targetId } of getOutgoingTargets(node)) {
          if (reachable.has(targetId)) {
            reverseAdj.get(targetId).push(nid);
          }
        }
      }

      let qHead = 0;
      while (qHead < endingQueue.length) {
        const curr = endingQueue[qHead];
        qHead += 1;
        for (const prev of reverseAdj.get(curr) || []) {
          if (!canReachEnding.has(prev)) {
            canReachEnding.add(prev);
            endingQueue.push(prev);
          }
        }
      }

      for (const nid of reachable) {
        if (!canReachEnding.has(nid)) {
          errors.push(
            makeDiagnostic(
              'STORY_NO_ENDING_PATH',
              `Story "${storyId}" reachable node "${nid}" cannot reach any is_ending=true terminal node`,
              { file, entityId: storyId, nodeId: nid },
            ),
          );
        }
      }
    }
  }

  return Object.freeze({
    errors: Object.freeze(errors),
    warnings: Object.freeze(warnings),
  });
}
