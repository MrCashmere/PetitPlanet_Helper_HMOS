const PAGE_ENTER_WINDOW_MS: number = 450;

let pageEnterAt: number = 0;

export function markPageEnter(): void {
  pageEnterAt = Date.now();
}

export function pageEnterPendingMs(): number {
  if (pageEnterAt <= 0) {
    return 0;
  }
  const elapsed: number = Date.now() - pageEnterAt;
  return elapsed < PAGE_ENTER_WINDOW_MS ? PAGE_ENTER_WINDOW_MS - elapsed : 0;
}

export function pageEnterWindowMs(): number {
  return PAGE_ENTER_WINDOW_MS;
}
