"use client";

interface SpinnerProps {
  /** Size in pixels. Default: 24 */
  size?: number;
  /** Border color. Default: currentColor (inherits text color) */
  className?: string;
}

/**
 * Circular loading indicator. Uses CSS animation for smooth, performant rotation.
 * Accessible: screen readers can be informed via aria-label on parent.
 */
export default function Spinner({ size = 24, className = "" }: SpinnerProps) {
  return (
    <div
      role="status"
      aria-hidden="true"
      className={`rounded-full border-2 border-current border-t-transparent animate-spin ${className}`}
      style={{ width: size, height: size }}
    />
  );
}
