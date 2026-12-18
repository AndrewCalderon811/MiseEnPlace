import { a1 as head } from "../../chunks/index.js";
function _page($$renderer) {
  head("1uha8ag", $$renderer, ($$renderer2) => {
    $$renderer2.title(($$renderer3) => {
      $$renderer3.push(`<title>Mise En Place</title>`);
    });
  });
  $$renderer.push(`<!---->---
import Title from './components/title.svelte';
--- <main class="min-h-screen bg-slate-50">`);
  Title($$renderer, { title: "Welcome to Mise En Place", class: "text-2xl" });
  $$renderer.push(`<!----> <div class="mx-auto mt-8 max-w-3xl space-y-6 px-4"><p class="text-lg text-slate-600">A self-hosted pantry tracker and meal planner.</p> <div class="grid gap-4 md:grid-cols-2"><a href="/recipes" class="rounded-lg border border-slate-200 bg-white p-6 shadow-sm transition hover:shadow-md"><h2 class="text-base font-medium text-slate-900">Recipes</h2> <p class="mt-1 text-sm text-slate-500">Browse and manage recipes</p></a> <a href="/stock" class="rounded-lg border border-slate-200 bg-white p-6 shadow-sm transition hover:shadow-md"><h2 class="text-base font-medium text-slate-900">Stock</h2> <p class="mt-1 text-sm text-slate-500">Track pantry inventory</p></a> <a href="/plans" class="rounded-lg border border-slate-200 bg-white p-6 shadow-sm transition hover:shadow-md"><h2 class="text-base font-medium text-slate-900">Meal Plans</h2> <p class="mt-1 text-sm text-slate-500">Plan your meals and meals</p></a> <a href="/shopping" class="rounded-lg border border-slate-200 bg-white p-6 shadow-sm transition hover:shadow-md"><h2 class="text-base font-medium text-slate-900">Shopping</h2> <p class="mt-1 text-sm text-slate-500">Shopping lists</p></a></div></div></main>`);
}
export {
  _page as default
};
