import Link from 'next/link';

export default function Home() {
  return (
    <div className="min-h-screen bg-black flex items-center justify-center px-4">
      <div className="text-center">
        <h1 className="text-5xl font-bold text-white mb-4">
          Welcome to Tickets
        </h1>
        <p className="text-gray-400 text-lg mb-8">
          Create and manage your blockchain-based events
        </p>
        <Link href="/create-event">
          <button className="bg-yellow-500 hover:bg-yellow-400 text-black font-bold px-8 py-4 rounded-lg transition-all transform hover:scale-105">
            Create New Event
          </button>
        </Link>
      </div>
    </div>
  );
}
