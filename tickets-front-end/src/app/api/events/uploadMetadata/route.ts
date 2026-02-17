import { NextRequest, NextResponse } from "next/server";
import { generateMetadataFiles } from "../../../../utils/eventMetadataGenerator";
import { uploadFilesToPinata } from "../../../../lib/pinata";

import crypto from "crypto";

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { eventName, eventDate, venue, capacity, ticketPrice, maxTicketsPerUser } = body;

    // 1. Simple validation
    if (!eventName || !eventDate || !venue || !capacity || ticketPrice == null || !maxTicketsPerUser) {
      return NextResponse.json({ error: "Missing fields" }, { status: 400 });
    }

    const eventId = crypto.randomUUID();

    // 2. Generate files in memory
    const files = generateMetadataFiles({
      eventName,
      eventDate,
      venue,
      capacity,
      ticketPrice,
      eventId
    });

    // 3. Upload to IPFS via Pinata
    const cid = await uploadFilesToPinata(files);

    // 4. Respond to Frontend with the BaseURI for the Smart Contract
    return NextResponse.json({
      success: true,
      baseURI: `ipfs://${cid}/`,
      eventId: eventId
    });

  } catch (error) {
    console.error("Error in Upload Metadata:", error);
    return NextResponse.json({ error: "Internal server error" }, { status: 500 });
  }
}
