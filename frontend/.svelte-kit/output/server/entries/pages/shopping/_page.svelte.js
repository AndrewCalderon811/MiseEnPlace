import { a1 as head } from "../../../chunks/index.js";
function _page($$renderer) {
  head("1nvm4ut", $$renderer, ($$renderer2) => {
    $$renderer2.title(($$renderer3) => {
      $$renderer3.push(`<title>Shopping — Mise En Place</title>`);
    });
  });
  $$renderer.push(`<!---->---
import Title from '../components/title.svelte';
--- <main class="p-6">`);
  Title($$renderer, { title: "Shopping Lists" });
  $$renderer.push(`<!----> <p class="mt-6 text-sm text-slate-400">Stub: connect to /api/shopping endpoint (P3+)</p></main>`);
}
export {
  _page as default
};
