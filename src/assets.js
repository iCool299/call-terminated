// Release stamp, taken from this module's own URL (?v=...): every release uses new URLs so browsers never serve stale files.
export const VERSION = new URL(import.meta.url).searchParams.get('v') || 'dev';
