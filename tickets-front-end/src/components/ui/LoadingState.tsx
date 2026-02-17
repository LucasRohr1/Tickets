"use client";

import Spinner from "./Spinner";

interface LoadingStateProps {
  /** Mensaje mostrado debajo del spinner. Único parámetro variable en la app. */
  message: string;
}

/**
 * Estado de carga estándar: spinner + texto. Layout y diseño fijos en toda la app.
 */
export default function LoadingState({ message }: LoadingStateProps) {
  return (
    <div
      className="flex flex-col items-center gap-3 shrink-0 py-4"
      role="status"
      aria-live="polite"
      aria-label={message}
    >
      <Spinner size={32} className="text-yellow-500" />
      <p className="text-gray-400">{message}</p>
    </div>
  );
}
