export const STALE_TIME = 45_000;

type Entry<T> = {
  data?: T;
  error: string;
  updatedAt: number;
  revision: number;
  requestedRevision: number;
  promise?: Promise<T>;
};

export class CachedResource<T> {
  private entry: Entry<T> = { error: "", updatedAt: 0, revision: -1, requestedRevision: 0 };
  private listeners = new Set<() => void>();

  snapshot = () => this.entry;
  subscribe = (listener: () => void) => {
    this.listeners.add(listener);
    return () => { this.listeners.delete(listener); };
  };

  private update(patch: Partial<Entry<T>>) {
    this.entry = { ...this.entry, ...patch };
    this.listeners.forEach((listener) => listener());
  }

  invalidate = () => {
    this.update({ requestedRevision: this.entry.requestedRevision + 1 });
  };

  load(loader: () => Promise<T>, describeError: (error: unknown) => string, staleTime = STALE_TIME) {
    const { data, updatedAt, revision, requestedRevision, promise } = this.entry;
    if (promise) return;
    if (data !== undefined && revision === requestedRevision && Date.now() - updatedAt < staleTime)
      return;

    const request = Promise.resolve().then(loader);
    this.update({ promise: request, error: "" });
    const finish = (result: Partial<Entry<T>>) => {
      if (this.entry.promise !== request) return;
      if (this.entry.requestedRevision === requestedRevision) {
        this.update({ ...result, promise: undefined });
      } else {
        // A write landed during this read. Keep the visible snapshot and fetch the new revision.
        this.update({ promise: undefined });
        if (this.listeners.size) this.load(loader, describeError, staleTime);
      }
    };
    void request.then(
      (value) => finish({ data: value, updatedAt: Date.now(), revision: requestedRevision }),
      (error) => finish({ error: describeError(error) }),
    );
  }

  clear() {
    this.update({ data: undefined, error: "", updatedAt: 0, revision: -1, promise: undefined });
  }
}

// Each key identifies one loader result type throughout a portal session.
export class ResourceCache {
  private entries = new Map<string, CachedResource<unknown>>();

  get<T>(key: string): CachedResource<T> {
    let resource = this.entries.get(key);
    if (!resource) {
      resource = new CachedResource<unknown>();
      this.entries.set(key, resource);
    }
    return resource as CachedResource<T>;
  }

  invalidate(key: string) {
    this.entries.get(key)?.invalidate();
  }

  invalidateTables(tables: Set<string>) {
    for (const [key, resource] of this.entries) {
      if (tables.has(key.slice(0, key.indexOf(":")))) resource.invalidate();
    }
  }

  clear() {
    this.entries.forEach((resource) => resource.clear());
    this.entries.clear();
  }
}
