export function tr(source: string, locale: string = ''): string { return source; }
export function trResource(source: string, locale?: string): string;
export function trResource(source: ResourceStr, locale?: string): ResourceStr;
export function trResource(source: ResourceStr, locale: string = ''): ResourceStr { return source; }
export function trMenu(items: MenuElement[], locale: string = ''): MenuElement[] { return items; }
