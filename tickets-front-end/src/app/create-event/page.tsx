import CreateEventForm from "../../components/createEventForm";

export default function CreateEventPage() {
  return (
    <div className="min-h-screen bg-black py-12 px-4">
      <div className="max-w-4xl mx-auto">
        <h1 className="text-4xl font-bold text-white mb-8 text-center">
          Create New Event
        </h1>
        <CreateEventForm />
      </div>
    </div>
  );
}
