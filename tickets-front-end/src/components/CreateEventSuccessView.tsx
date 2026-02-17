"use client";
import { useState, useEffect } from "react";
import { fetchNftMediaUrl } from "../utils/fetchNftMedia";
import { getExplorerTxUrl } from "../app/constants";
import LoadingState from "./ui/LoadingState";

export interface CreateEventSuccessViewProps {
  txHash: string;
  baseURI: string;
  eventName?: string;
  onCreateAnother: () => void;
}

export default function CreateEventSuccessView({
  txHash,
  baseURI,
  eventName,
  onCreateAnother,
}: CreateEventSuccessViewProps) {
  const [mediaUrl, setMediaUrl] = useState<string | null>(null);
  const [isLoadingMedia, setIsLoadingMedia] = useState(true);
  const [mediaError, setMediaError] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
  
    async function loadMedia() {
      setIsLoadingMedia(true);
      setMediaError(null);
      setMediaUrl(null);
  
      try {
        const url = await fetchNftMediaUrl(baseURI);
        if (!cancelled) setMediaUrl(url);
      } catch (err) {
        if (!cancelled) {
          setMediaError(err instanceof Error ? err.message : "Failed to load media");
        }
      } finally {
        if (!cancelled) setIsLoadingMedia(false);
      }
    }
  
    loadMedia();
  
    return () => {
      cancelled = true;
    };
  }, [baseURI]);

  return (
    <section
      className="max-w-xl mx-auto bg-[#111] p-6 md:p-8 rounded-2xl border border-gray-800 shadow-2xl
                 max-h-[calc(100vh-5rem)] overflow-y-auto flex flex-col gap-4"
    >
      <h2 className="text-2xl md:text-3xl font-bold text-green-500 shrink-0 text-center">
        {eventName ? `${eventName} created successfully!` : "Event created successfully!"}
      </h2>
      <p className="text-gray-300 shrink-0 text-center">
        <a
          href={getExplorerTxUrl(txHash)}
          target="_blank"
          rel="noopener noreferrer"
          className="text-yellow-500 hover:underline"
        >
          View BaseScan
        </a>
      </p>
      {isLoadingMedia && <LoadingState message="Loading NFT" />}
      {mediaError && <p className="text-amber-500 shrink-0">Failed to load preview</p>}
      {mediaUrl && !mediaError && (
        <div className="min-h-0 flex-1 mt-2">
          <video
            src={mediaUrl}
            controls
            autoPlay
            muted
            loop
            className="w-full max-h-[45vh] object-contain rounded-lg"
          />
        </div>
      )}
      <button
        onClick={onCreateAnother}
        className="mt-2 shrink-0 w-full bg-yellow-500 hover:bg-yellow-400 text-black font-bold py-3 rounded-lg"
      >
        Create another event
      </button>
    </section>
  );
}
