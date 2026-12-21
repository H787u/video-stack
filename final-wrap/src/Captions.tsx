import React from "react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { FONT_FAMILY } from "./fonts";
import type { CaptionWord } from "./props";

const LIME = "#c6f432";
const WHITE = "#ffffff";
const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

type Word = { w: string; s: number; e: number };
type Chunk = { words: Word[]; s: number; e: number };

/** Group words into short karaoke chunks (max 3 words). A pause of 80 ms or more
 *  (sentence, comma, breath) starts a new chunk, and the words of each phrase are
 *  split evenly so a phrase never ends with an orphan word. */
function buildChunks(input: CaptionWord[]): Chunk[] {
  const words: Word[] = (input || [])
    .filter((w) => w && typeof w.w === "string" && Number.isFinite(w.s) && Number.isFinite(w.e))
    .map((w) => ({ w: w.w, s: Math.max(0, w.s), e: Math.max(w.s + 0.05, w.e) }));
  const segments: Word[][] = [];
  let cur: Word[] = [];
  for (const w of words) {
    if (cur.length > 0 && w.s - cur[cur.length - 1].e > 0.08) {
      segments.push(cur);
      cur = [];
    }
    cur.push(w);
  }
  if (cur.length > 0) segments.push(cur);

  const chunks: Chunk[] = [];
  for (const seg of segments) {
    const n = seg.length;
    const k = Math.ceil(n / 3);
    const base = Math.floor(n / k);
    const extra = n % k;
    let idx = 0;
    for (let c = 0; c < k; c++) {
      const size = base + (c < extra ? 1 : 0);
      const group = seg.slice(idx, idx + size);
      idx += size;
      chunks.push({
        words: group,
        s: Math.max(0, group[0].s - 0.05),
        e: group[group.length - 1].e + 0.05,
      });
    }
  }
  // no overlap between chunks
  for (let k = 1; k < chunks.length; k++) {
    if (chunks[k].s < chunks[k - 1].e) chunks[k].s = chunks[k - 1].e + 0.001;
  }
  return chunks;
}

/**
 * Burned word-by-word captions: heavy white uppercase with a dark stroke and
 * shadow, the word being spoken in lime. Sits in the lower-middle third,
 * away from the TikTok / Reels / Shorts UI zones.
 */
export const BoldCaptions: React.FC<{ words: CaptionWord[]; bottom: number }> = ({ words, bottom }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const t = frame / fps;
  const chunks = React.useMemo(() => buildChunks(words || []), [words]);
  if (chunks.length === 0) return null;

  const safeBottom = Number.isFinite(bottom) ? bottom : 410;
  const chunk = chunks.find((c) => t >= c.s && t < c.e);
  const chunkOpacity = chunk ? interpolate(t, [chunk.s, chunk.s + 0.05], [0, 1], clamp) : 0;
  const chunkY = chunk ? interpolate(t, [chunk.s, chunk.s + 0.08], [14, 0], clamp) : 14;

  let activeIdx = 0;
  if (chunk) {
    chunk.words.forEach((w, i) => {
      if (t >= w.s - 0.02) activeIdx = i;
    });
  }

  return (
    <>
      {/* soft scrim so the captions read over bright photos too */}
      <div
        style={{
          position: "absolute",
          left: 0,
          right: 0,
          bottom: safeBottom - 130,
          height: 400,
          background: "radial-gradient(ellipse 580px 180px at 50% 52%, rgba(6,8,12,0.44), rgba(6,8,12,0) 72%)",
          pointerEvents: "none",
        }}
      />
      {chunk ? (
        <div
          style={{
            position: "absolute",
            left: 56,
            right: 56,
            bottom: safeBottom,
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "center",
            alignItems: "flex-end",
            columnGap: 20,
            rowGap: 2,
            opacity: chunkOpacity,
            transform: `translateY(${chunkY}px)`,
            fontFamily: FONT_FAMILY,
            fontWeight: 900,
            fontSize: 72,
            lineHeight: 1.04,
            letterSpacing: -0.5,
            textTransform: "uppercase",
            textAlign: "center",
          }}
        >
          {chunk.words.map((w, i) => {
            const isActive = i === activeIdx;
            const popIn = interpolate(t, [w.s - 0.02, w.s + 0.06], [0, 1], clamp);
            const scale = isActive ? 1 + 0.08 * (1 - popIn) : 1;
            return (
              <span
                key={i}
                style={{
                  display: "inline-block",
                  color: isActive ? LIME : WHITE,
                  transform: `scale(${scale})`,
                  transformOrigin: "center bottom",
                  WebkitTextStroke: "11px rgba(8,10,14,0.92)",
                  paintOrder: "stroke fill",
                  textShadow: "0 6px 0 rgba(0,0,0,0.5), 0 0 22px rgba(0,0,0,0.62)",
                  whiteSpace: "nowrap",
                }}
              >
                {w.w}
              </span>
            );
          })}
        </div>
      ) : null}
    </>
  );
};
