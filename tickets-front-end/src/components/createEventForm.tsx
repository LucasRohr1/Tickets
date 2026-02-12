"use client";
import { useState } from "react";
import InputField from "../components/ui/inputField";

export default function CreateEventForm() {

  const [name, setName] = useState("");
  const [dateTime, setDateTime] = useState(""); // Guarda el valor del datetime-local
  const [unixTimestamp, setUnixTimestamp] = useState(""); // Guarda el timestamp Unix
  const [venue, setVenue] = useState("");
  const [capacity, setCapacity] = useState("");
  const [price, setPrice] = useState("");
  const [maxPerUser, setMaxPerUser] = useState("");
  const [loading, setLoading] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);

    const eventData = {
      eventName: name,
      eventDate: Number(unixTimestamp), // Envía el timestamp Unix como número
      venue: venue,
      capacity: Number(capacity),
      ticketPrice: Number(price), // Recuerda manejar los 6 decimales de USDC después
      maxTicketsPerUser: Number(maxPerUser),
    };

    try {
      const response = await fetch("/api/events/prepare", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(eventData),
      });
      const data = await response.json();
      console.log("Evento preparado:", data);
      alert("Evento listo para ser minteado en la blockchain");
    } catch (error) {
      console.error("Error:", error);
    } finally {
      setLoading(false);
    }
  };

  return (
    <section className="max-w-xl mx-auto bg-[#111] p-8 rounded-2xl border border-gray-800 shadow-2xl">
      <h2 className="text-3xl font-bold text-white mb-6">Crear Nuevo Evento</h2>
      
      <form onSubmit={handleSubmit} className="flex flex-col gap-5">
        <InputField 
          label="Event Name" 
          placeholder="Ej. Rock Concert 2026" 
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
              
              // Convierte la fecha seleccionada a Unix timestamp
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
          disabled={loading}
          className="mt-4 w-full bg-yellow-500 hover:bg-yellow-400 text-black font-bold py-3 rounded-lg 
                     transition-all transform active:scale-95 disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {loading ? "Preparing Metadata..." : "Create Event"}
        </button>
      </form>
    </section>
  );
}