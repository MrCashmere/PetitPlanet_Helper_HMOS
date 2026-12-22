export class ListDataSource<T> implements IDataSource {
  private items: T[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number {
    return this.items.length;
  }

  getData(index: number): T {
    return this.items[index];
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const pos: number = this.listeners.indexOf(listener);
    if (pos >= 0) {
      this.listeners.splice(pos, 1);
    }
  }

  setAll(items: T[]): void {

    this.items = items.slice();
    this.notify([{ type: DataOperationType.RELOAD }]);
  }

  append(items: T[]): void {
    if (items.length === 0) {
      return;
    }
    const index = this.items.length;
    for (const item of items) {
      this.items.push(item);
    }
    this.notify([{ type: DataOperationType.ADD, index: index, count: items.length }]);
  }

  prepend(items: T[]): void {
    this.insertAt(0, items);
  }

  insertAt(index: number, items: T[]): void {
    if (!Number.isInteger(index) || index < 0 || index > this.items.length || items.length === 0) {
      return;
    }
    if (items.length === 1) {
      this.items.splice(index, 0, items[0]);
    } else {
      this.items = this.items.slice(0, index).concat(items, this.items.slice(index));
    }
    this.notify([{ type: DataOperationType.ADD, index: index, count: items.length }]);
  }

  removeAt(index: number, count: number): void {
    if (!Number.isInteger(index) || !Number.isInteger(count) || index < 0 || count <= 0
      || index + count > this.items.length) {
      return;
    }
    this.items.splice(index, count);
    this.notify([{ type: DataOperationType.DELETE, index: index, count: count }]);
  }

  move(from: number, to: number): void {
    if (!Number.isInteger(from) || !Number.isInteger(to) || from === to
      || Math.min(from, to) < 0 || Math.max(from, to) >= this.items.length) {
      return;
    }
    const item = this.items.splice(from, 1)[0];
    this.items.splice(to, 0, item);
    this.notify([{ type: DataOperationType.MOVE, index: { from: from, to: to } }]);
  }

  reconcile(next: T[]): void {
    const old = this.items;
    let prefix = 0;
    while (prefix < old.length && prefix < next.length && old[prefix] === next[prefix]) {
      prefix++;
    }
    if (prefix === old.length) {
      this.append(next.slice(prefix));
      return;
    }
    let suffix = 0;
    while (suffix < old.length - prefix && suffix < next.length - prefix
      && old[old.length - 1 - suffix] === next[next.length - 1 - suffix]) {
      suffix++;
    }
    if (prefix + suffix === old.length) {
      this.insertAt(prefix, next.slice(prefix, next.length - suffix));
      return;
    }
    if (prefix + suffix === next.length) {
      this.removeAt(prefix, old.length - next.length);
      return;
    }

    const nextItems = new Set<T>(next);
    for (let i = old.length - 1; i >= prefix; i--) {
      if (!nextItems.has(old[i])) {
        this.removeAt(i, 1);
      }
    }
    for (let i = prefix; i < next.length; i++) {
      if (this.items[i] === next[i]) {
        continue;
      }
      const from = this.items.indexOf(next[i], i + 1);
      if (from >= 0) {
        this.move(from, i);
      } else {
        let end = i + 1;
        while (end < next.length && this.items.indexOf(next[end], i) < 0) {
          end++;
        }
        this.insertAt(i, next.slice(i, end));
        i = end - 1;
      }
    }
  }

  private notify(operations: DataOperation[]): void {
    for (const listener of this.listeners.slice()) {
      if (typeof listener.onDatasetChange === 'function') {
        listener.onDatasetChange(operations);
      } else {
        listener.onDataReloaded();
      }
    }
  }

  replaceAt(index: number, item: T, key: string): void {
    if (!Number.isInteger(index) || index < 0 || index >= this.items.length) {
      return;
    }
    this.items[index] = item;
    this.notify([{ type: DataOperationType.CHANGE, index: index, key: key }]);
  }

  clear(): void {
    this.setAll([]);
  }

  snapshot(): T[] {
    return this.items;
  }
}
