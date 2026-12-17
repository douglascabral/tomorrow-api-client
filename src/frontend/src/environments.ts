import type { Environment, RequestNode } from './workspace-api';

type NewID = () => string;

function containsNode(node: RequestNode, id: string): boolean {
  return node.id === id || (node.children ?? []).some((child) => containsNode(child, id));
}

function findNode(nodes: RequestNode[], id: string): RequestNode | undefined {
  for (const node of nodes) {
    const found = node.id === id ? node : findNode(node.children ?? [], id);
    if (found) return found;
  }
  return undefined;
}

/** Returns the top-level collection that holds the node, which owns its environments. */
export function rootCollection(collections: RequestNode[], nodeID: string | undefined): RequestNode | undefined {
  return nodeID ? collections.find((collection) => containsNode(collection, nodeID)) : undefined;
}

export function copyEnvironments(environments: Environment[], fromID: string, toID: string, newID: NewID): Environment[] {
  return environments
    .filter((environment) => environment.collectionId === fromID)
    .map((environment) => ({ ...environment, id: newID(), collectionId: toID, values: { ...environment.values } }));
}

function availableName(name: string, suffix: string, taken: Environment[]): string {
  return taken.some((environment) => environment.name === name) ? `${name} (${suffix})` : name;
}

// Environments of a collection moved into another one follow it to the new
// top-level collection. Environments of deleted collections are dropped.
function adoptOrphans(collections: RequestNode[], environments: Environment[]): Environment[] {
  const rootIDs = new Set(collections.map((collection) => collection.id));
  const result = environments.filter((environment) => rootIDs.has(environment.collectionId ?? ''));
  for (const environment of environments) {
    if (!environment.collectionId || rootIDs.has(environment.collectionId)) continue;
    const root = rootCollection(collections, environment.collectionId);
    if (!root) continue;
    const siblings = result.filter((item) => item.collectionId === root.id);
    const movedName = findNode(collections, environment.collectionId)?.name ?? '';
    result.push({ ...environment, collectionId: root.id, name: availableName(environment.name, movedName, siblings) });
  }
  return result;
}

/**
 * Keeps every top-level collection with its own environments. Environments saved
 * without a collection, from versions that shared them across the workspace, are
 * copied into each collection. Returns the given array when nothing changes.
 */
export function syncEnvironments(collections: RequestNode[], environments: Environment[], defaultName: string, newID: NewID): Environment[] {
  const shared = environments.filter((environment) => !environment.collectionId);
  if (!collections.length) return shared.length === environments.length ? environments : shared;
  const owned = adoptOrphans(collections, environments);
  const added = collections.flatMap((collection) => {
    const copies = shared.map((environment) => ({ ...environment, id: newID(), collectionId: collection.id }));
    if (copies.length || owned.some((environment) => environment.collectionId === collection.id)) return copies;
    return [{ id: newID(), collectionId: collection.id, name: defaultName, values: {} }];
  });
  const unchanged = !added.length && owned.length === environments.length && owned.every((environment) => environments.includes(environment));
  return unchanged ? environments : [...owned, ...added];
}
