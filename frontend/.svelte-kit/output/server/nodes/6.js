

export const index = 6;
let component_cache;
export const component = async () => component_cache ??= (await import('../entries/pages/stock/_page.svelte.js')).default;
export const imports = ["_app/immutable/nodes/6.BtLVq0aS.js","_app/immutable/chunks/CVKj9SfP.js","_app/immutable/chunks/DcRT3OCP.js","_app/immutable/chunks/BNZGX6SB.js","_app/immutable/chunks/CarYFNz7.js"];
export const stylesheets = [];
export const fonts = [];
