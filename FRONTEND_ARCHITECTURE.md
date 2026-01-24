# Frontend MVP - Ticketing Platform (7 días)

## Stack Tecnológico Confirmado

- **Framework**: Next.js 14 (App Router)
- **Styling**: Tailwind CSS
- **Web3**: Wagmi + Viem
- **Wallet**: RainbowKit
- **State**: React Context
- **Indexer**: Rindexer (solo eventos) + GraphQL
- **Network**: Base Sepolia → Base Mainnet

## Arquitectura de Datos

```mermaid
flowchart LR
    subgraph frontend [Frontend Next.js]
        UI[UI Components]
        Wagmi[Wagmi Hooks]
        Context[React Context]
    end
    
    subgraph dataLayer [Data Layer]
        Rindexer[Rindexer + Postgres]
        GraphQL[GraphQL API]
        Blockchain[Base Blockchain]
    end
    
    UI -->|Events queries| GraphQL
    GraphQL -->|Query| Rindexer
    Rindexer -->|Indexes| Blockchain
    
    UI -->|Tickets/Marketplace| Wagmi
    Wagmi -->|Direct read/write| Blockchain
```

**Estrategia de Datos:**
- **Eventos**: Rindexer + GraphQL (fast queries, filtering, search)
- **Tickets**: Lectura directa con wagmi (useReadContract)
- **Marketplace**: Lectura directa con wagmi (useReadContract)
- **Transacciones**: wagmi (useWriteContract, useSimulateContract)

## Estructura del Proyecto

```
frontend/
├── src/
│   ├── app/                      # Next.js App Router
│   │   ├── layout.tsx           # Root layout con providers
│   │   ├── page.tsx             # Home - Browse events
│   │   ├── events/
│   │   │   └── [id]/page.tsx   # Event detail + buy tickets
│   │   ├── my-tickets/
│   │   │   └── page.tsx        # User's NFTs
│   │   ├── marketplace/
│   │   │   └── page.tsx        # Browse listings
│   │   ├── create-event/
│   │   │   └── page.tsx        # Host: Create event
│   │   └── dashboard/
│   │       └── page.tsx        # Host: Analytics + withdraw
│   ├── components/
│   │   ├── ui/                 # Shadcn-style components
│   │   ├── EventCard.tsx
│   │   ├── TicketCard.tsx
│   │   ├── MarketplaceListing.tsx
│   │   └── ConnectButton.tsx
│   ├── hooks/
│   │   ├── useEventManager.ts  # EventManager contract
│   │   ├── useTicketNFT.ts     # TicketNFT contract
│   │   ├── useMarketplace.ts   # Marketplace contract
│   │   └── useEvents.ts        # GraphQL queries
│   ├── context/
│   │   └── AppContext.tsx      # Global state
│   ├── lib/
│   │   ├── wagmi-config.ts     # Wagmi + RainbowKit setup
│   │   ├── graphql-client.ts   # GraphQL client
│   │   └── utils.ts            # Helpers
│   ├── contracts/
│   │   ├── EventManager.json   # ABI
│   │   ├── Marketplace.json    # ABI
│   │   └── TicketNFT.json      # ABI
│   └── graphql/
│       └── queries.ts          # Rindexer queries
├── public/
├── tailwind.config.js
├── next.config.js
└── package.json
```

## Implementación por Fases (7 Días)

### Día 1: Setup + Infraestructura (Fundación)

**1.1 Next.js + Tailwind Setup**
```bash
npx create-next-app@latest frontend --typescript --tailwind --app
cd frontend
```

**1.2 Instalar Dependencias**
```bash
npm install wagmi viem @tanstack/react-query
npm install @rainbow-me/rainbowkit
npm install graphql graphql-request
npm install @apollo/client  # si prefieres Apollo
```

**1.3 Configurar Wagmi + RainbowKit**
- Crear `src/lib/wagmi-config.ts` con Base Sepolia + Base Mainnet
- Setup RainbowKit theme (dark mode)
- Configurar USDC contract address por network

**1.4 Layout Root con Providers**
```tsx
// src/app/layout.tsx
<WagmiProvider>
  <QueryClientProvider>
    <RainbowKitProvider>
      <AppContextProvider>
        {children}
      </AppContextProvider>
    </RainbowKitProvider>
  </QueryClientProvider>
</WagmiProvider>
```

**1.5 Copiar ABIs de contratos**
- Copiar de `contracts/out/` a `frontend/src/contracts/`

**Entregable Día 1**: App conecta wallet, muestra address, cambio de network funciona

---

### Día 2: Rindexer Setup + Browse Events

**2.1 Rindexer Configuration**
- Crear `rindexer.yaml` para indexar EventManager events:
  - `EventCreated`
  - `TicketPurchased`
- Schema Postgres para eventos
- Setup GraphQL endpoint

**2.2 GraphQL Client Setup**
```typescript
// src/lib/graphql-client.ts
import { GraphQLClient } from 'graphql-request'
export const client = new GraphQLClient(process.env.NEXT_PUBLIC_GRAPHQL_URL)
```

**2.3 Queries de Eventos**
```typescript
// src/graphql/queries.ts
export const GET_EVENTS = gql`
  query GetEvents {
    events(orderBy: eventDate_DESC) {
      id
      name
      description
      date
      venue
      capacity
      pricePerTicket
      host
      ticketsSold
    }
  }
`
```

**2.4 Hook useEvents**
```typescript
// src/hooks/useEvents.ts
export function useEvents() {
  const { data, isLoading } = useQuery({
    queryKey: ['events'],
    queryFn: () => client.request(GET_EVENTS)
  })
  return { events: data?.events, isLoading }
}
```

**2.5 Home Page - Browse Events**
- Grid de EventCards
- Filtros básicos (upcoming, past)
- Link a event detail

**Entregable Día 2**: Ver lista de eventos indexados desde Rindexer

---

### Día 3: Buy Tickets (Primary Sale)

**3.1 Hook useEventManager**
```typescript
// src/hooks/useEventManager.ts
export function useBuyTickets() {
  const { writeContract, isPending } = useWriteContract()
  
  const buyTickets = async (eventId: bigint, seatNumbers: bigint[], price: bigint) => {
    // 1. Approve USDC
    // 2. Call EventManager.buyTickets()
  }
  
  return { buyTickets, isPending }
}
```

**3.2 Event Detail Page**
```typescript
// src/app/events/[id]/page.tsx
- Fetch event data (GraphQL)
- Read available seats (wagmi)
- Seat selector component
- Buy tickets flow:
  1. Select seats
  2. Approve USDC
  3. Buy tickets
  4. Show confirmation + NFTs minted
```

**3.3 USDC Approval Flow**
- useApproveUSDC hook
- Check current allowance
- Request approval if needed

**Entregable Día 3**: Usuario puede comprar tickets y recibe NFTs

---

### Día 4: My Tickets + Host Create Event

**4.1 My Tickets Page**
```typescript
// src/app/my-tickets/page.tsx
- Fetch user's events (GraphQL filter by buyer)
- For each event, read user's NFTs (useReadContract)
- Display TicketCards with metadata
- "List for Resale" button per ticket
```

**4.2 Hook para leer NFTs del usuario**
```typescript
// src/hooks/useTicketNFT.ts
export function useUserTickets(eventId: bigint, userAddress: Address) {
  // Read TicketNFT.balanceOf()
  // Iterate and get tokenIds owned by user
  return { tickets, isLoading }
}
```

**4.3 Create Event Page (Host Flow)**
```typescript
// src/app/create-event/page.tsx
<form>
  <input name="name" />
  <input name="date" type="datetime-local" />
  <input name="venue" />
  <input name="capacity" type="number" />
  <input name="price" type="number" />
  <button>Create Event</button>
</form>
```

**4.4 Hook useCreateEvent**
```typescript
export function useCreateEvent() {
  const { writeContract } = useWriteContract()
  
  const createEvent = async (eventData) => {
    await writeContract({
      address: EVENT_MANAGER_ADDRESS,
      abi: EventManagerABI,
      functionName: 'createEvent',
      args: [...]
    })
  }
}
```

**Entregable Día 4**: Usuarios ven sus tickets, Hosts crean eventos

---

### Día 5: Marketplace - List & Buy

**5.1 List Ticket for Resale**
```typescript
// src/components/ListTicketModal.tsx
- Input: resale price
- Flow:
  1. Approve NFT to Marketplace
  2. Call Marketplace.listTicket()
  3. Show listing confirmation
```

**5.2 Hook useMarketplace**
```typescript
// src/hooks/useMarketplace.ts
export function useListTicket() {
  // 1. useWriteContract for NFT.approve()
  // 2. useWriteContract for Marketplace.listTicket()
}

export function useBuyTicket() {
  // 1. Approve USDC
  // 2. Marketplace.buyTicket()
}
```

**5.3 Marketplace Page**
```typescript
// src/app/marketplace/page.tsx
- Read Marketplace.nextListingId
- Loop listings and read Marketplace.listings(id)
- Filter active listings
- Display MarketplaceListingCard
- Buy button per listing
```

**5.4 Read Listings con wagmi**
```typescript
export function useMarketplaceListings() {
  const { data: nextId } = useReadContract({
    address: MARKETPLACE_ADDRESS,
    abi: MarketplaceABI,
    functionName: 'nextListingId'
  })
  
  // Use multicall to read all listings efficiently
  const { data: listings } = useReadContracts({
    contracts: Array.from({ length: nextId }, (_, i) => ({
      address: MARKETPLACE_ADDRESS,
      abi: MarketplaceABI,
      functionName: 'listings',
      args: [BigInt(i + 1)]
    }))
  })
  
  // Filter active listings
  return listings.filter(l => l.status === 0) // Active
}
```

**Entregable Día 5**: Marketplace funcional - list y buy resales

---

### Día 6: Host Dashboard + Polish

**6.1 Host Dashboard**
```typescript
// src/app/dashboard/page.tsx
- Show host's events (GraphQL query filtered by host address)
- For each event:
  - Total tickets sold (from Rindexer)
  - Revenue generated
  - Available balance to withdraw
- Withdraw earnings button
```

**6.2 Hook useWithdrawEarnings**
```typescript
export function useWithdrawEarnings() {
  const { writeContract } = useWriteContract()
  
  const withdraw = async () => {
    await writeContract({
      address: EVENT_MANAGER_ADDRESS,
      abi: EventManagerABI,
      functionName: 'withdrawEarnings'
    })
  }
}
```

**6.3 Polish UI/UX**
- Loading states (skeletons)
- Error handling (toasts/alerts)
- Transaction pending states
- Success confirmations
- Responsive design mobile
- Dark mode polish

**Entregable Día 6**: Host dashboard completo + UI pulido

---

### Día 7: Testing + Deploy + Documentation

**7.1 Testing Manual**
- Test complete user flow en Sepolia
- Test complete host flow en Sepolia
- Test marketplace flow en Sepolia
- Fix bugs encontrados

**7.2 Environment Variables**
```env
NEXT_PUBLIC_GRAPHQL_URL=http://localhost:4000/graphql
NEXT_PUBLIC_EVENT_MANAGER_ADDRESS=0x...
NEXT_PUBLIC_MARKETPLACE_ADDRESS=0x...
NEXT_PUBLIC_USDC_ADDRESS=0x...
NEXT_PUBLIC_WALLETCONNECT_PROJECT_ID=...
```

**7.3 Deploy**
- Deploy a Vercel (Next.js optimizado)
- Configure env vars en Vercel
- Setup Rindexer en Railway/Render
- Test production build

**7.4 Documentation**
```markdown
# FRONTEND.md
- Como correr localmente
- Como deployar
- Arquitectura
- Environment variables
- Troubleshooting
```

**Entregable Día 7**: App deployed y funcional en testnet

---

## Componentes UI Clave

### EventCard Component
```tsx
interface EventCardProps {
  event: {
    id: bigint
    name: string
    date: bigint
    venue: string
    pricePerTicket: bigint
    ticketsSold: number
    capacity: number
  }
}

export function EventCard({ event }: EventCardProps) {
  const soldOut = event.ticketsSold >= event.capacity
  
  return (
    <div className="border rounded-lg p-4 hover:shadow-lg">
      <h3>{event.name}</h3>
      <p>{new Date(Number(event.date) * 1000).toLocaleDateString()}</p>
      <p>{event.venue}</p>
      <p>${formatUSDC(event.pricePerTicket)}</p>
      <p>{event.ticketsSold} / {event.capacity} sold</p>
      {soldOut ? (
        <Badge>Sold Out</Badge>
      ) : (
        <Link href={`/events/${event.id}`}>
          <Button>Buy Tickets</Button>
        </Link>
      )}
    </div>
  )
}
```

### MarketplaceListing Component
```tsx
export function MarketplaceListing({ listing }) {
  const { buyTicket, isPending } = useBuyTicket()
  
  return (
    <div className="border rounded-lg p-4">
      <p>Event: {listing.eventId}</p>
      <p>Seat: {listing.tokenId.toString()}</p>
      <p>Price: ${formatUSDC(listing.price)}</p>
      <p>Seller: {truncateAddress(listing.seller)}</p>
      <Button 
        onClick={() => buyTicket(listing.listingId)}
        disabled={isPending}
      >
        {isPending ? 'Buying...' : 'Buy Ticket'}
      </Button>
    </div>
  )
}
```

## React Context Structure

```tsx
// src/context/AppContext.tsx
interface AppContextType {
  // UI State
  sidebarOpen: boolean
  setSidebarOpen: (open: boolean) => void
  
  // User State
  userRole: 'user' | 'host' | null
  setUserRole: (role: 'user' | 'host' | null) => void
  
  // Transaction State
  pendingTx: string | null
  setPendingTx: (hash: string | null) => void
}

export function AppContextProvider({ children }) {
  const [sidebarOpen, setSidebarOpen] = useState(false)
  const [userRole, setUserRole] = useState<'user' | 'host' | null>(null)
  const [pendingTx, setPendingTx] = useState<string | null>(null)
  
  return (
    <AppContext.Provider value={{ 
      sidebarOpen, 
      setSidebarOpen,
      userRole,
      setUserRole,
      pendingTx,
      setPendingTx
    }}>
      {children}
    </AppContext.Provider>
  )
}
```

## Consideraciones de Rendimiento

**1. Multicall para leer múltiples listings**
- Usar `useReadContracts` de wagmi para batch reads
- Evita múltiples llamadas RPC individuales

**2. GraphQL Caching**
- React Query cache por 5 minutos
- Revalidate on window focus

**3. Lazy Loading**
- Next.js dynamic imports para pages pesadas
- Suspense boundaries

**4. Optimistic Updates**
- Update UI inmediatamente
- Revert si transaction falla

## Testing Strategy

**Manual Testing Checklist:**
- [ ] Connect wallet (MetaMask)
- [ ] Switch network (Sepolia ↔ Mainnet)
- [ ] Browse events
- [ ] Buy tickets (approve USDC + buy)
- [ ] View my tickets
- [ ] List ticket for resale (approve NFT + list)
- [ ] Buy from marketplace (approve USDC + buy)
- [ ] Create event (host)
- [ ] View dashboard (host)
- [ ] Withdraw earnings (host)

## Deployment

**Vercel Deploy:**
```bash
# Install Vercel CLI
npm i -g vercel

# Deploy
cd frontend
vercel --prod
```

**Environment Setup:**
- Copy `.env.example` to `.env.local`
- Configure contract addresses per network
- Get WalletConnect Project ID from cloud.walletconnect.com

## Post-MVP Enhancements (Semana 2+)

- Search & filters en events
- Event images (IPFS v2)
- QR codes para tickets
- Email notifications
- Event analytics avanzados
- Seller reputation
- Ticket transfer (gift)
- Cancel listing desde My Tickets
- Price history en marketplace
- Admin panel

## Riesgos y Mitigaciones

**Riesgo 1: Rindexer setup complejo**
- Mitigación: Start simple, solo eventos básicos
- Fallback: Leer eventos directo del blockchain si falla

**Riesgo 2: Tiempo apretado (7 días)**
- Mitigación: Priorizar features core primero
- Fase 1-4 (Días 1-4) son CRÍTICOS
- Fase 5-7 (Días 5-7) se pueden simplificar

**Riesgo 3: RPC rate limits**
- Mitigación: Usar Alchemy/Infura con tier gratuito
- Implementar exponential backoff

---

## Stack Final

```
Frontend:         Next.js 14 + React + TypeScript
Styling:          Tailwind CSS
Web3:             Wagmi v2 + Viem
Wallet:           RainbowKit
State:            React Context
Data:             Rindexer (events) + Direct reads (tickets/marketplace)
Deploy:           Vercel
Indexer Deploy:   Railway/Render
Database:         Postgres (via Rindexer)
```

## Success Metrics

Al final de la semana deberías tener:
- ✅ App deployada en Vercel
- ✅ Conecta wallet funcional
- ✅ Browse events (indexados)
- ✅ Buy tickets (primary)
- ✅ View my tickets
- ✅ Marketplace (list + buy)
- ✅ Create event (host)
- ✅ Host dashboard + withdraw
- ✅ Responsive design
- ✅ Testnet + Mainnet support
