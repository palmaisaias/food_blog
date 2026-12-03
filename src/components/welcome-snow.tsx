"use client";

import { type CSSProperties, useEffect, useState } from "react";

const seenKey = "tuesday-table:welcome-snow-seen";
const flakeCount = 32;

export function WelcomeSnow() {
  const [flakes, setFlakes] = useState<CSSProperties[]>([]);

  useEffect(() => {
    const frame = window.requestAnimationFrame(() => {
      try {
        const storage = window.sessionStorage;
        if (storage.getItem(seenKey)) return;
        storage.setItem(seenKey, "1");
      } catch {
        return;
      }

      if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

      setFlakes(Array.from({ length: flakeCount }, (_, index) => ({
        left: `${(index + Math.random()) / flakeCount * 100}%`,
        "--flake-size": `${2 + Math.random() * 5}px`,
        "--flake-drift": `${(Math.random() - 0.5) * 130}px`,
        animationDuration: `${4 + Math.random() * 3}s`,
        animationDelay: `${-Math.random() * 5}s`,
        opacity: 0.45 + Math.random() * 0.45,
      })));
    });

    return () => window.cancelAnimationFrame(frame);
  }, []);

  if (flakes.length === 0) return null;

  return (
    <div className="welcome-snow" aria-hidden="true" onAnimationEnd={() => setFlakes([])}>
      {flakes.map((style, index) => <span className="welcome-snowflake" key={index} style={style} />)}
    </div>
  );
}
