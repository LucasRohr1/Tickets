interface EventParams {
    eventName: string;
    eventDate: string;
    venue: string;
    capacity: number;
    ticketPrice: number;
    eventId: string;
   }
   
   
   // Video CID compartido (el mismo para todos los eventos)
   const VIDEO_CID = "bafybeicqdbafu7majy6myogiv6qz2l2rlo6azlsv5tamzbjxrdsoexggoi";
   
   
   /**
   * Generates metadata files in memory as File objects
   * No filesystem dependencies - everything in memory
   * @param params Event parameters
   * @returns Array of File objects ready to upload to IPFS
   */
   export function generateMetadataFiles(params: EventParams): File[] {
    const files: File[] = [];
   
   
    for (let seatNumber = 1; seatNumber <= params.capacity; seatNumber++) {
      const metadata = {
        name: `${params.eventName} - Seat #${seatNumber}`,
        description: `Ticket for ${params.eventName} at ${params.venue} on ${params.eventDate}. This NFT grants access to the event and is transferable only via the official marketplace. Powered by Base blockchain.`,
        image: `ipfs://${VIDEO_CID}`,
        animation_url: `ipfs://${VIDEO_CID}`,
        external_url: `https://your-platform.com/events/${params.eventId}`,
        attributes: [
          { trait_type: "Event Name", value: params.eventName },
          { trait_type: "Event Date", value: params.eventDate },
          { trait_type: "Venue", value: params.venue },
          { trait_type: "Seat Number", value: seatNumber.toString() },
          { trait_type: "Ticket Price", value: params.ticketPrice },
          { trait_type: "Event ID", value: params.eventId },
        ],
      };
   
   
      // Crear Blob con el JSON
      const blob = new Blob([JSON.stringify(metadata, null, 2)], {
        type: "application/json",
      });
   
   
      // Convertir Blob a File
      const file = Object.assign(blob, {
        name: `${seatNumber}.json`,
        lastModified: Date.now(),
      }) as File;
   
   
      files.push(file);
    }
   
   
    return files;
   }
   