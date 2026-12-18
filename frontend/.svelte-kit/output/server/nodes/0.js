

export const index = 0;
let component_cache;
export const component = async () => component_cache ??= (await import('../entries/pages/_layout.svelte.js')).default;
export const imports = ["_app/immutable/nodes/0.Dq9Q0pok.js","_app/immutable/chunks/CVKj9SfP.js","_app/immutable/chunks/DcRT3OCP.js","_app/immutable/chunks/BNZGX6SB.js"];
export const stylesheets = [];
export const fonts = [];
