import { continueRender, delayRender, staticFile } from "remotion";

// Inter variable font (OFL), bundled in public/fonts/InterVariable.ttf (install.sh fetches it).
const family = "StackInter";
const handle = delayRender("load StackInter font");

const style = document.createElement("style");
style.textContent = `@font-face {
  font-family: "${family}";
  src: url("${staticFile("fonts/InterVariable.ttf")}") format("truetype");
  font-weight: 100 900;
  font-style: normal;
  font-display: block;
}`;
document.head.appendChild(style);

Promise.all([
  document.fonts.load(`500 46px "${family}"`),
  document.fonts.load(`700 44px "${family}"`),
  document.fonts.load(`900 92px "${family}"`),
])
  .catch(() => undefined)
  .finally(() => continueRender(handle));

export const FONT_FAMILY = `"${family}", "DejaVu Sans", Arial, sans-serif`;
