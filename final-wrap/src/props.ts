export type CaptionWord = { w: string; s: number; e: number };

export type FinalWrapProps = {
  /** File name inside public/, copied there by scripts/wrap.mjs. */
  videoSrc: string;
  /** Full source duration in seconds (from ffprobe). */
  durationInSeconds: number;
  /** Logo file inside public/. */
  logo: string;
  /** Brand word shown beside the logo. "[part]" paints that part lime (e.g. "Your[Brand]"). "" = logo only. */
  brand?: string;
  /** Overlay hook text for the first seconds. "[word]" paints that part lime. "" hides the hook. */
  hook: string;
  hookSeconds: number;
  /** End card. "" hides a field. */
  ctaTitle: string;
  ctaText: string;
  price: string;
  url: string;
  ctaSeconds: number;
  showLogo: boolean;
  /** "top-left": animated badge (logo + brand) at the start of the video; "top-right": static corner watermark at logoOpacity for the whole video. */
  logoCorner?: "top-left" | "top-right";
  /** Constant opacity of the top-right corner watermark (0..1). */
  logoOpacity?: number;
  /** Word-level captions burned in the lower-middle third ([{w, s, e}]); [] turns them off. */
  captions?: CaptionWord[];
  /** Distance in px from the bottom edge to the caption block (default 410). */
  captionBottom?: number;
  /** Small line at the bottom of the end card ("" hides it). */
  ctaFooter?: string;
};

export const FPS = 30;

export const defaultProps: FinalWrapProps = {
  videoSrc: "source.mp4",
  durationInSeconds: 10,
  logo: "logo.png",
  brand: "",
  hook: "",
  hookSeconds: 2,
  ctaTitle: "",
  ctaText: "",
  price: "",
  url: "",
  ctaSeconds: 2.6,
  showLogo: false,
  logoCorner: "top-right",
  logoOpacity: 0.85,
  captions: [],
  captionBottom: 410,
  ctaFooter: "Link in bio · Tap to shop",
};
