import React from "react";
import {
  AbsoluteFill,
  Img,
  OffthreadVideo,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { FONT_FAMILY } from "./fonts";
import { BoldCaptions } from "./Captions";
import { FPS, type FinalWrapProps } from "./props";

// Theme — edit these constants to re-skin the whole wrap (colors are also in Captions.tsx).
const NAVY = "#1d2128";
const NAVY_DEEP = "#131820";
const LIME = "#c6f432";
const LIME_DEEP = "#b8e60d";
const PINK = "#f0146a";
const WHITE = "#ffffff";
const MUTED = "#c7d0dc";

/** "[text]" becomes a lime span (accentColor). */
const Highlight: React.FC<{ text: string; accentColor?: string }> = ({ text, accentColor = LIME }) => {
  const parts = text.split(/(\[[^\]]+\])/g).filter((p) => p.length > 0);
  return (
    <>
      {parts.map((part, i) =>
        part.startsWith("[") && part.endsWith("]") ? (
          <span key={i} style={{ color: accentColor }}>
            {part.slice(1, -1)}
          </span>
        ) : (
          <span key={i}>{part}</span>
        ),
      )}
    </>
  );
};

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

export const FinalWrap: React.FC<FinalWrapProps> = ({
  videoSrc,
  logo,
  brand,
  hook,
  hookSeconds,
  ctaTitle,
  ctaText,
  price,
  url,
  ctaSeconds,
  showLogo,
  logoCorner,
  logoOpacity,
  captions,
  captionBottom,
  ctaFooter,
}) => {
  const frame = useCurrentFrame();
  const { fps, durationInFrames } = useVideoConfig();

  // Timing (guard against NaN/empty props from the CLI)
  const safeHookSec = Number.isFinite(hookSeconds) && hookSeconds > 0 ? hookSeconds : 2;
  const safeCtaSec = Number.isFinite(ctaSeconds) && ctaSeconds > 0 ? ctaSeconds : 2.6;
  const hookText = hook ?? "";
  const titleText = ctaTitle ?? "";
  const brandText = (brand ?? "").trim();
  const footerText = ctaFooter === undefined ? "Link in bio · Tap to shop" : (ctaFooter ?? "").trim();
  const hookFrames = hookText.trim() ? Math.min(durationInFrames, Math.max(1, Math.round(safeHookSec * fps))) : 0;
  const ctaFrames = titleText.trim() ? Math.min(durationInFrames, Math.max(1, Math.round(safeCtaSec * fps))) : 0;
  const ctaStart = durationInFrames - ctaFrames;
  const inHook = hookFrames > 0 && frame < hookFrames;
  const inCta = ctaFrames > 0 && frame >= ctaStart;

  // Persistent logo — hidden while the end card shows its own large logo.
  const logoIn = spring({ frame, fps, config: { damping: 14, stiffness: 130, mass: 0.6 } });
  const badgeOpacity = inCta ? 0 : logoIn;

  // Hook overlay: in at frame 0, out over the last 8 frames of its window.
  const hookIn = spring({ frame, fps, config: { damping: 13, stiffness: 150, mass: 0.7 } });
  const hookOut = interpolate(frame, [hookFrames - 8, hookFrames], [1, 0], clamp);
  const hookOpacity = interpolate(frame, [0, 4], [0, 1], clamp) * hookOut;
  const hookY = interpolate(hookIn, [0, 1], [-44, 0]) + interpolate(hookOut, [0, 1], [0, -26]);
  const hookScale = interpolate(hookIn, [0, 1], [0.92, 1]);

  // End card local timeline
  const f = frame - ctaStart;
  const cardOpacity = interpolate(f, [0, 10], [0, 1], clamp);
  const logoPop = spring({ frame: f, fps, config: { damping: 12, stiffness: 110, mass: 0.8 } });
  const logoScale = interpolate(logoPop, [0, 1], [0.55, 1]);
  const logoRotate = interpolate(logoPop, [0, 1], [-10, 0]);
  const rise = (delay: number) => {
    const p = spring({ frame: Math.max(0, f - delay), fps, config: { damping: 15, stiffness: 120, mass: 0.7 } });
    return { opacity: interpolate(p, [0, 0.6], [0, 1], clamp), transform: `translateY(${interpolate(p, [0, 1], [56, 0])}px)` };
  };
  const pulse = 1 + 0.025 * Math.sin((f / fps) * Math.PI * 2 * 1.4);

  // URL split: domain on top, path below.
  const slash = url.indexOf("/");
  const domain = slash === -1 ? url : url.slice(0, slash);
  const path = slash === -1 ? "" : url.slice(slash);

  const hookLines = hookText.split("\n");
  const corner = logoCorner === "top-right" ? "top-right" : "top-left";
  const safeLogoOpacity = Number.isFinite(logoOpacity) ? Math.min(1, Math.max(0, logoOpacity as number)) : 1;

  return (
    <AbsoluteFill style={{ backgroundColor: "#000", fontFamily: FONT_FAMILY }}>
      <OffthreadVideo
        src={staticFile(videoSrc)}
        style={{ width: "100%", height: "100%", objectFit: "cover" }}
      />

      {/* Hook — first hookSeconds */}
      {inHook ? (
        <div
          style={{
            position: "absolute",
            top: 268,
            left: 56,
            right: 56,
            display: "flex",
            justifyContent: "center",
            opacity: hookOpacity,
            transform: `translateY(${hookY}px) scale(${hookScale})`,
          }}
        >
          <div
            style={{
              position: "relative",
              backgroundColor: "rgba(19, 24, 32, 0.88)",
              border: `3px solid rgba(198, 244, 50, 0.6)`,
              borderRadius: 46,
              padding: "40px 54px 44px",
              boxShadow: "0 20px 60px rgba(0,0,0,0.5)",
              maxWidth: 960,
            }}
          >
            <div style={{ display: "flex", flexDirection: "column", alignItems: "center" }}>
              {hookLines.map((line, i) => (
                <div
                  key={i}
                  style={{
                    fontSize: hookLines.length > 2 ? 68 : 88,
                    fontWeight: 900,
                    lineHeight: 1.08,
                    letterSpacing: -1.5,
                    color: WHITE,
                    textAlign: "center",
                    textShadow: "0 4px 0 rgba(0,0,0,0.35)",
                    whiteSpace: "pre-wrap",
                  }}
                >
                  <Highlight text={line} />
                </div>
              ))}
            </div>
            <div
              style={{
                position: "absolute",
                left: "50%",
                bottom: -4,
                width: 190,
                height: 12,
                marginLeft: -95,
                borderRadius: 8,
                background: `linear-gradient(90deg, ${LIME}, ${PINK})`,
              }}
            />
          </div>
        </div>
      ) : null}

      {/* Persistent logo badge — top-left */}
      {showLogo && logo && !inCta && corner === "top-left" ? (
        <div
          style={{
            position: "absolute",
            top: 64,
            left: 48,
            display: "flex",
            alignItems: "center",
            gap: 18,
            opacity: badgeOpacity,
            transform: `scale(${interpolate(logoIn, [0, 1], [0.8, 1])})`,
            transformOrigin: "left center",
          }}
        >
          <Img
            src={staticFile(logo)}
            style={{
              width: 132,
              height: 132,
              borderRadius: 34,
              border: `4px solid ${LIME_DEEP}`,
              boxShadow: "0 10px 28px rgba(0,0,0,0.45)",
              objectFit: "cover",
              display: "block",
            }}
          />
          {brandText ? (
            <div
              style={{
                backgroundColor: "rgba(19, 24, 32, 0.78)",
                borderRadius: 999,
                padding: "14px 28px",
                color: WHITE,
                fontSize: 42,
                fontWeight: 800,
                letterSpacing: -0.5,
                lineHeight: 1,
              }}
            >
              <Highlight text={brandText} />
            </div>
          ) : null}
        </div>
      ) : null}

      {/* Persistent corner watermark — top-right, static, constant opacity */}
      {showLogo && logo && corner === "top-right" ? (
        <div
          style={{
            position: "absolute",
            top: 54,
            right: 44,
            display: "flex",
            alignItems: "center",
            gap: 14,
            opacity: safeLogoOpacity,
          }}
        >
          {brandText ? (
            <div
              style={{
                backgroundColor: "rgba(19, 24, 32, 0.78)",
                borderRadius: 999,
                padding: "11px 22px 12px",
                color: WHITE,
                fontSize: 34,
                fontWeight: 800,
                letterSpacing: -0.5,
                lineHeight: 1,
              }}
            >
              <Highlight text={brandText} />
            </div>
          ) : null}
          <Img
            src={staticFile(logo)}
            style={{
              width: 112,
              height: 112,
              borderRadius: 26,
              border: "3px solid rgba(198, 244, 50, 0.55)",
              boxShadow: "0 10px 26px rgba(0, 0, 0, 0.45)",
              objectFit: "cover",
              display: "block",
            }}
          />
        </div>
      ) : null}

      {/* CTA end card — last ctaSeconds */}
      {inCta ? (
        <AbsoluteFill
          style={{
            opacity: cardOpacity,
            background: `radial-gradient(640px 640px at 88% 6%, rgba(198,244,50,0.22), transparent 62%), radial-gradient(720px 720px at 6% 96%, rgba(240,20,106,0.24), transparent 64%), linear-gradient(180deg, ${NAVY} 0%, ${NAVY_DEEP} 100%)`,
            alignItems: "center",
            justifyContent: "center",
            padding: "0 70px",
          }}
        >
          <div style={{ display: "flex", flexDirection: "column", alignItems: "center", width: "100%" }}>
            {showLogo && logo ? (
              <Img
                src={staticFile(logo)}
                style={{
                  width: 280,
                  height: 280,
                  borderRadius: 66,
                  border: `6px solid ${LIME_DEEP}`,
                  boxShadow: "0 24px 64px rgba(0,0,0,0.55), 0 0 0 14px rgba(198,244,50,0.12)",
                  objectFit: "cover",
                  display: "block",
                  transform: `scale(${logoScale}) rotate(${logoRotate}deg)`,
                }}
              />
            ) : null}

            {brandText ? (
              <div
                style={{
                  marginTop: 34,
                  color: LIME,
                  fontSize: 36,
                  fontWeight: 800,
                  letterSpacing: 14,
                  textIndent: 14,
                  opacity: interpolate(f, [6, 18], [0, 1], clamp),
                }}
              >
                <Highlight text={brandText} />
              </div>
            ) : null}

            {ctaTitle.trim() ? (
              <div
                style={{
                  marginTop: 24,
                  color: WHITE,
                  fontSize: 96,
                  fontWeight: 900,
                  lineHeight: 1.04,
                  letterSpacing: -2.5,
                  textAlign: "center",
                  whiteSpace: "pre-wrap",
                  maxWidth: 940,
                  ...rise(4),
                }}
              >
                {ctaTitle}
              </div>
            ) : null}

            {ctaText.trim() ? (
              <div
                style={{
                  marginTop: 28,
                  color: MUTED,
                  fontSize: 44,
                  fontWeight: 500,
                  lineHeight: 1.3,
                  textAlign: "center",
                  maxWidth: 900,
                  ...rise(8),
                }}
              >
                {ctaText}
              </div>
            ) : null}

            {price.trim() ? (
              <div
                style={{
                  marginTop: 46,
                  backgroundColor: LIME,
                  color: "#151a22",
                  fontSize: 46,
                  fontWeight: 800,
                  letterSpacing: -0.5,
                  lineHeight: 1,
                  whiteSpace: "nowrap",
                  padding: "28px 46px",
                  borderRadius: 999,
                  boxShadow: "0 16px 40px rgba(198,244,50,0.28)",
                  ...rise(12),
                  transform: `${rise(12).transform} scale(${pulse})`,
                }}
              >
                {price}
              </div>
            ) : null}

            {url.trim() ? (
              <div
                style={{
                  marginTop: 34,
                  backgroundColor: "rgba(255,255,255,0.07)",
                  border: "3px solid rgba(255,255,255,0.28)",
                  borderRadius: 34,
                  padding: "24px 46px 26px",
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  maxWidth: 940,
                  ...rise(16),
                }}
              >
                <div style={{ color: LIME, fontSize: 28, fontWeight: 800, letterSpacing: 6, textIndent: 6 }}>
                  SHOP NOW
                </div>
                <div style={{ marginTop: 10, color: WHITE, fontSize: 44, fontWeight: 800, letterSpacing: -0.5 }}>
                  {domain}
                </div>
                {path ? (
                  <div
                    style={{
                      marginTop: 6,
                      color: "#9aa5b4",
                      fontSize: 27,
                      fontWeight: 500,
                      wordBreak: "break-all",
                      textAlign: "center",
                    }}
                  >
                    {path}
                  </div>
                ) : null}
              </div>
            ) : null}

            {footerText ? (
              <div
                style={{
                  marginTop: 30,
                  color: "#8b95a3",
                  fontSize: 32,
                  fontWeight: 600,
                  opacity: interpolate(f, [20, 32], [0, 1], clamp),
                }}
              >
                {footerText}
              </div>
            ) : null}
          </div>
        </AbsoluteFill>
      ) : null}

      {/* Burned word-by-word captions — lower-middle third */}
      <BoldCaptions words={captions ?? []} bottom={captionBottom ?? 410} />
    </AbsoluteFill>
  );
};

export { FPS };
