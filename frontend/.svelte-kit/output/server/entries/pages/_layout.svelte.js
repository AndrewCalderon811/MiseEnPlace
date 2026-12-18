import { a0 as slot } from "../../chunks/index.js";
function _layout($$renderer, $$props) {
  $$renderer.push(`<!---->---
import './app.css';
--- <!--[-->`);
  slot($$renderer, $$props, "default", {});
  $$renderer.push(`<!--]-->`);
}
export {
  _layout as default
};
