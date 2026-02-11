"use client";
import Image from 'next/image';
import { ConnectButton } from '@rainbow-me/rainbowkit';
import Link from 'next/link';

export default function Header() {
  return (
    <header className="flex items-center justify-between px-8 py-4 bg-[#1a1a1a] border-b border-gray-800">
      <div className="flex items-center gap-3">
            <Link href="/">
                <div className="relative w-12 h-12 rounded-full overflow-hidden ring-2 ring-yellow-500/60 bg-black">
                    <Image
                        src="/images/ticket.png"
                        alt="Tickets Logo"
                        fill
                        sizes="48px"
                        className="object-cover transition-opacity duration-200 hover:opacity-70"
                        priority
                    />
                </div>
            </Link>

  <h1 className="text-2xl font-bold text-white tracking-tight">
    Tickets
  </h1>
</div>

        <ConnectButton/>

    </header>
  );
}