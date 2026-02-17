"use client";
import { useState, useEffect } from "react";
import InputField from "../components/ui/inputField";
import CreateEventSuccessView from "./CreateEventSuccessView";
import { useCreateEvent } from "../hooks/useCreateEvent";

interface SuccessMetadata {
  baseURI: string;
  eventName: string;
}

export default function CreateEventForm() {
  const [name, setName] = useState("");
  const [dateTime, setDateTime] = useState("");
  const [unixTimestamp, setUnixTimestamp] = useState("");
  const [venue, setVenue] = useState("");
  const [capacity, setCapacity] = useState("");
  const [price, setPrice] = useState("");
  const [maxPerUser, setMaxPerUser] = useState("");

  const [loading, setLoading] = useState(false);
  const [successMetadata, setSuccessMetadata] = useState<SuccessMetadata | null>(null);
  const [showSuccessView, setShowSuccessView] = useState(false);
  const { createEventOnChain, isProcessing, isSuccess, hash, error } = useCreateEvent();

  // =============================== Handle success and error ================================
  useEffect(() => {
    if (isSuccess) {
      setLoading(false);
      setShowSuccessView(true);
      setName("");
      setDateTime("");
      setVenue("");
      setCapacity("");
      setPrice("");
      setMaxPerUser("");
    }
  }, [isSuccess, hash]);
  
  useEffect(() => {
    if (error) {
      console.error("❌ Contract error:", error);
      alert(`Error creating event: ${error.message}`);
      setLoading(false);
    }
  }, [error]);

  // ===============================Handle submit================================
  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();

    if (!name || !unixTimestamp || !venue || !capacity || !price || !maxPerUser) {
      alert("Please fill all fields");
      return;
    }
  
    if (Number(capacity) <= 0 || Number(price) < 0 || Number(maxPerUser) <= 0) {
      alert("Please enter valid positive numbers");
      return;
    }

    const minTimestamp = Math.floor(Date.now() / 1000) + 86400; // +24h en segundos
    if (Number(unixTimestamp) < minTimestamp) {
      alert("Event date must be from tomorrow onwards");
      return;
    }

    setLoading(true);
 
    // Upload metadata to IPFS
    const eventData = {
      eventName: name,
      eventDate: Number(unixTimestamp), 
      venue,
      capacity: Number(capacity),
      ticketPrice: Number(price), 
      maxTicketsPerUser: Number(maxPerUser),
    };

    try {
      const response = await fetch("/api/events/uploadMetadata", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(eventData),
      });
      
      if (!response.ok) {
        throw new Error("Failed to upload metadata to IPFS");
      }
      
      const data = await response.json();
      console.log("Event metadata uploaded to IPFS:", data);
      
      // Check if baseURI was returned
      if (!data.baseURI) {
        throw new Error("No baseURI returned from IPFS upload");
      }

      setSuccessMetadata({ baseURI: data.baseURI, eventName: name });

      // Create event on chain
      createEventOnChain({
        name: name,
        unixTimestamp: Number(unixTimestamp),
        capacity: Number(capacity),
        price: price,
        maxPerUser: Number(maxPerUser),
        baseURI: data.baseURI, // Pass the baseURI from IPFS
      });

    } catch (error) {
      console.error("Error uploading event metadata:", error);
      alert(`Error: ${error instanceof Error ? error.message : "Failed to create event"}`);
      setLoading(false);
    }
  }    
  

// ===============================Render================================

  if (showSuccessView && hash && successMetadata) {
    return (
      <CreateEventSuccessView
        txHash={hash}
        baseURI={successMetadata.baseURI}
        eventName={successMetadata.eventName}
        onCreateAnother={() => setShowSuccessView(false)}
      />
    );
  }

  return (
    <section className="max-w-xl mx-auto bg-[#111] p-8 rounded-2xl border border-gray-800 shadow-2xl">
      <h2 className="text-3xl font-bold text-white mb-6">Create New Event</h2>
      
      <form onSubmit={handleSubmit} className="flex flex-col gap-5">
        <InputField 
          label="Event Name" 
          placeholder="Example: Rock Concert 2026" 
          value={name} 
          onChange={(e) => setName(e.target.value)} 
        />

        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <InputField 
            label="Event Date , Time" 
            type="datetime-local"
            placeholder="2026-02-11 Time: 21:00" 
            value={dateTime} 
            onChange={(e) => {
              const selectedDateTime = e.target.value;
              setDateTime(selectedDateTime);
              
              // Convert selected date to Unix timestamp
              if (selectedDateTime) {
                const dateObject = new Date(selectedDateTime);
                const timestamp = Math.floor(dateObject.getTime() / 1000);
                setUnixTimestamp(timestamp.toString());
              }
            }} 
          />
          <InputField 
            label="Venue" 
            placeholder="Estadio Centenario" 
            value={venue} 
            onChange={(e) => setVenue(e.target.value)} 
          />
        </div>

        <div className="grid grid-cols-3 gap-4">
          <InputField 
            label="Capacity" 
            type="number" 
            placeholder="500" 
            value={capacity} 
            onChange={(e) => setCapacity(e.target.value)} 
          />
          <InputField 
            label="Price (USD)" 
            type="number" 
            placeholder="25" 
            value={price} 
            onChange={(e) => setPrice(e.target.value)} 
          />
          <InputField 
            label="Max per User" 
            type="number" 
            placeholder="4" 
            value={maxPerUser} 
            onChange={(e) => setMaxPerUser(e.target.value)} 
          />
        </div>

        <button 
          type="submit" 
          disabled={loading || isProcessing}
          className="mt-4 w-full bg-yellow-500 hover:bg-yellow-400 text-black font-bold py-3 rounded-lg 
                     transition-all transform active:scale-95 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {isProcessing ? "Confirming transaction..." : 
            loading ? "Preparing Event Metadata..." : 
            "Create Event"}
        </button>
      </form>
    </section>
  );
}