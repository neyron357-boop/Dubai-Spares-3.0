#!/bin/bash
set -euo pipefail

# DUBAI SPARES CIS - Setup Script
# Reconstructs the full React/Vite/TypeScript mobile application.

echo "Reconstructing Dubai Spares CIS project..."

# Create directory structure
mkdir -p screens

# 1. Configuration & Project Root
cat <<'EOF' > package.json
{
  "name": "dubai-spares-cis",
  "version": "1.4.0",
  "private": true,
  "type": "module",
  "dependencies": {
    "react": "^19.2.4",
    "react-dom": "^19.2.4",
    "react-router-dom": "^7.13.0",
    "lucide-react": "^0.563.0"
  },
  "devDependencies": {
    "@types/react": "^19.0.0",
    "@types/react-dom": "^19.0.0",
    "typescript": "^5.0.0",
    "vite": "^5.0.0",
    "@vitejs/plugin-react": "^4.0.0"
  },
  "scripts": {
    "dev": "vite",
    "build": "tsc && vite build",
    "preview": "vite preview"
  }
}
EOF

cat <<'EOF' > tsconfig.json
{
  "compilerOptions": {
    "target": "ESNext",
    "useDefineForClassFields": true,
    "lib": ["DOM", "DOM.Iterable", "ESNext"],
    "allowJs": false,
    "skipLibCheck": true,
    "esModuleInterop": false,
    "allowSyntheticDefaultImports": true,
    "strict": true,
    "forceConsistentCasingInFileNames": true,
    "module": "ESNext",
    "moduleResolution": "Node",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "noEmit": true,
    "jsx": "react-jsx"
  },
  "include": ["./**/*.ts", "./**/*.tsx"]
}
EOF

cat <<'EOF' > vite.config.ts
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  build: {
    target: 'esnext',
    outDir: 'dist'
  }
});
EOF

# 2. Entry Points
cat <<'EOF' > index.html
<!DOCTYPE html>
<html lang="ru" class="dark">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">
    <meta name="apple-mobile-web-app-capable" content="yes">
    <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
    <meta name="theme-color" content="#000000">
    <link rel="manifest" href="manifest.webmanifest">
    <title>DUBAI SPARES CIS</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <script src="https://cdnjs.cloudflare.com/ajax/libs/jspdf/2.5.1/jspdf.umd.min.js"></script>
    <script src="https://cdnjs.cloudflare.com/ajax/libs/html2canvas/1.4.1/html2canvas.min.js"></script>
</head>
<body class="antialiased">
    <div id="root"></div>
    <script type="module" src="index.tsx"></script>
    <script>
      if ('serviceWorker' in navigator) {
        window.addEventListener('load', () => {
          navigator.serviceWorker.register('sw.js').then(reg => {
            console.log('SW registered');
          }).catch(err => {
            console.log('SW error', err);
          });
        });
      }
    </script>
</body>
</html>
EOF

cat <<'EOF' > index.tsx
import React from 'react';
import ReactDOM from 'react-dom/client';
import App from './App';

const rootElement = document.getElementById('root');
if (!rootElement) {
  throw new Error("Could not find root element to mount to");
}

const root = ReactDOM.createRoot(rootElement);
root.render(
  <React.StrictMode>
    <App />
  </React.StrictMode>
);
EOF

# 3. Core Logic
cat <<'EOF' > types.ts
export interface Car {
  id: string;
  make: string;
  model: string;
  year: string;
  vin?: string;
  priority: 'low' | 'medium' | 'high';
  status: 'in_progress' | 'completed' | 'cancelled' | 'trash';
  archiveReason?: string;
  profit?: number;
  totalOrderSumAED?: number; 
  clientName: string;
  clientSource: string;
  media?: string[]; 
  createdAt: number;
  deletedAt?: number;
}

export interface AppConfig {
  id: 'main';
  whatsappNumber: string;
  defaultMarkup: number;
  targetCurrency: string;
  targetRate: number;     
  termsAndConditions: string;
}

export interface Part {
  id: string;
  carId: string;
  name: string;
  status: 'active' | 'found';
  referenceMedia: string[]; 
}

export interface Offer {
  id: string;
  partId: string;
  media: string[]; 
  costPrice: string; 
  shopName: string;
  phone: string;
  locationText?: string;
  lat?: number;
  lng?: number;
  createdAt: number;
  bundleId?: string;
  isBundle?: boolean;
}

export interface Contact {
  id: string;
  name: string;
  phone: string;
  lastLocationText?: string;
  lastLat?: number;
  lastLng?: number;
  lastUsedAt: number;
  makes: string[]; 
  models: string[]; 
  years: string[];
  media?: string[];
}
EOF

cat <<'EOF' > db.ts
import { Car, Part, Offer, Contact, AppConfig } from './types';

const DB_NAME = 'DubaiSparesDB';
const DB_VERSION = 4; 

export class Database {
  private db: IDBDatabase | null = null;
  private initPromise: Promise<void> | null = null;

  async init(): Promise<void> {
    if (this.db) return;
    if (this.initPromise) return this.initPromise;

    this.initPromise = new Promise((resolve, reject) => {
      const request = indexedDB.open(DB_NAME, DB_VERSION);
      request.onupgradeneeded = (event) => {
        const db = (event.target as IDBOpenDBRequest).result;
        if (!db.objectStoreNames.contains('cars')) db.createObjectStore('cars', { keyPath: 'id' });
        if (!db.objectStoreNames.contains('parts')) db.createObjectStore('parts', { keyPath: 'id' });
        if (!db.objectStoreNames.contains('offers')) db.createObjectStore('offers', { keyPath: 'id' });
        if (!db.objectStoreNames.contains('contacts')) db.createObjectStore('contacts', { keyPath: 'phone' });
        if (!db.objectStoreNames.contains('config')) db.createObjectStore('config', { keyPath: 'id' });
      };
      request.onsuccess = () => {
        this.db = request.result;
        this.initPromise = null;
        resolve();
      };
      request.onerror = () => {
        this.initPromise = null;
        reject(request.error);
      };
    });
    await this.initPromise;
  }

  private async ensureInit(): Promise<void> {
    if (!this.db) await this.init();
  }

  private getStore(name: string, mode: IDBTransactionMode = 'readonly') {
    if (!this.db) throw new Error('DB not init');
    return this.db.transaction(name, mode).objectStore(name);
  }

  async getConfig(): Promise<AppConfig> {
    const defaultConfig: AppConfig = { 
      id: 'main', 
      whatsappNumber: '', 
      defaultMarkup: 15,
      targetCurrency: 'RUB',
      targetRate: 25.0,
      termsAndConditions: "1. Предоплата 100%\n2. Возврат только по браку"
    };
    const config = await this.getById<AppConfig>('config', 'main');
    return config || defaultConfig;
  }

  async getAll<T>(storeName: string): Promise<T[]> {
    await this.ensureInit();
    return new Promise((resolve, reject) => {
      const store = this.getStore(storeName);
      const request = store.getAll();
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  }

  async getById<T>(storeName: string, id: string): Promise<T | undefined> {
    await this.ensureInit();
    return new Promise((resolve, reject) => {
      const store = this.getStore(storeName);
      const request = store.get(id);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  }

  async put<T>(storeName: string, data: T): Promise<void> {
    await this.ensureInit();
    return new Promise((resolve, reject) => {
      const store = this.getStore(storeName, 'readwrite');
      const request = store.put(data);
      request.onsuccess = () => resolve();
      request.onerror = () => reject(request.error);
    });
  }

  async delete(storeName: string, id: string): Promise<void> {
    await this.ensureInit();
    return new Promise((resolve, reject) => {
      const store = this.getStore(storeName, 'readwrite');
      const request = store.delete(id);
      request.onsuccess = () => resolve();
      request.onerror = () => reject(request.error);
    });
  }

  async saveOffer(offer: Offer, car: Car): Promise<void> {
    await this.ensureInit();
    const cleanPhone = offer.phone.replace(/\D/g, '');
    const sanitizedOffer = { ...offer, phone: cleanPhone };
    
    await this.put('offers', sanitizedOffer);

    if (cleanPhone) {
      const existing = await this.getById<Contact>('contacts', cleanPhone);
      const storeName = offer.shopName && offer.shopName !== 'БЕЗ НАЗВАНИЯ' 
        ? offer.shopName 
        : (existing?.name || 'БЕЗ НАЗВАНИЯ');

      const contact: Contact = {
        id: existing?.id || crypto.randomUUID(),
        name: storeName.toUpperCase(),
        phone: cleanPhone,
        lastLocationText: sanitizedOffer.locationText || existing?.lastLocationText,
        lastLat: sanitizedOffer.lat || existing?.lastLat,
        lastLng: sanitizedOffer.lng || existing?.lastLng,
        lastUsedAt: Date.now(),
        makes: Array.from(new Set([...(existing?.makes || []), car.make.toUpperCase()])),
        models: Array.from(new Set([...(existing?.models || []), car.model.toUpperCase()])),
        years: Array.from(new Set([...(existing?.years || []), car.year.toUpperCase()])),
        media: existing?.media || []
      };
      await this.put('contacts', contact);
    }
  }

  async trashCar(carId: string): Promise<void> {
    const car = await this.getById<Car>('cars', carId);
    if (car) await this.put('cars', { ...car, status: 'trash', deletedAt: Date.now() });
  }

  async exportDatabase(): Promise<string> {
    const data = {
      cars: await this.getAll('cars'),
      parts: await this.getAll('parts'),
      offers: await this.getAll('offers'),
      contacts: await this.getAll('contacts'),
      config: await this.getAll('config')
    };
    return JSON.stringify(data);
  }

  async importDatabase(json: string): Promise<void> {
    const data = JSON.parse(json);
    for (const store of ['cars', 'parts', 'offers', 'contacts', 'config']) {
      const items = data[store] || [];
      for (const item of items) await this.put(store, item);
    }
  }

  close() { if(this.db) { this.db.close(); this.db = null; } }
}

export const db = new Database();
EOF

cat <<'EOF' > App.tsx
import React, { useEffect, useState } from 'react';
import { HashRouter, Routes, Route, Link, useLocation } from 'react-router-dom';
import { Car as CarIcon, BarChart3, Users } from 'lucide-react';
import { db } from './db';
import Tasks from './screens/Tasks';
import NewOrder from './screens/NewOrder';
import PartDetail from './screens/PartDetail';
import Contacts from './screens/Contacts';
import CarDetail from './screens/CarDetail';
import Statistics from './screens/Statistics';
import VendorSlider from './screens/VendorSlider';
import EstimateView from './screens/EstimateView';
import Settings from './screens/Settings';

const GlobalStyles = () => (
  <style>{`
    :root {
      --safe-top: env(safe-area-inset-top, 0px);
      --safe-bottom: env(safe-area-inset-bottom, 0px);
      --accent: #f59e0b;
      --nav-height: calc(4.5rem + var(--safe-bottom));
    }
    
    * { 
      box-sizing: border-box; 
      -webkit-tap-highlight-color: transparent; 
      touch-action: manipulation;
    }

    body { 
      margin: 0; 
      padding: 0; 
      background: black; 
      color: white; 
      font-family: -apple-system, system-ui, sans-serif; 
      overflow-x: hidden; 
      width: 100vw; 
      height: 100vh; 
      height: 100dvh; 
      -webkit-user-select: none;
      user-select: none;
    }

    .app-container { display: flex; flex-direction: column; height: 100vh; height: 100dvh; width: 100vw; max-width: 448px; margin: 0 auto; overflow: hidden; position: relative; background: #000; }
    .scroll-container { flex: 1; overflow-y: auto; overflow-x: hidden; -webkit-overflow-scrolling: touch; padding-bottom: 280px; }
    .no-scrollbar::-webkit-scrollbar { display: none; }
    .glass { background: rgba(10, 10, 10, 0.94); backdrop-filter: blur(30px); -webkit-backdrop-filter: blur(30px); }
    .active-scale:active { transform: scale(0.95); opacity: 0.7; }
    .action-bar-fixed { position: absolute; bottom: var(--nav-height); left: 0; right: 0; z-index: 100; padding: 0 1.5rem 1.5rem 1.5rem; pointer-events: none; }
    .action-bar-fixed > * { pointer-events: auto; }

    .snap-container { 
      scroll-snap-type: x mandatory; 
      display: flex; 
      overflow-x: auto; 
      -webkit-overflow-scrolling: touch; 
      height: 100%;
      touch-action: pan-x;
    }
    .snap-slide { 
      scroll-snap-align: start; 
      flex: 0 0 100%; 
      width: 100%; 
      height: 100%;
      outline: none;
    }

    @keyframes fadeIn { from { opacity: 0; transform: translateY(10px); } to { opacity: 1; transform: translateY(0); } }
    @keyframes modalUp { from { transform: translateY(100%); } to { transform: translateY(0); } }
    .animate-fadeIn { animation: fadeIn 0.4s cubic-bezier(0.16, 1, 0.3, 1) forwards; }
    .animate-modalUp { animation: modalUp 0.5s cubic-bezier(0.16, 1, 0.3, 1) forwards; }
    
    input, select, textarea {
      font-size: 16px !important;
    }
  `}</style>
);

const BottomNav = () => {
  const location = useLocation();
  const activeClass = "text-amber-500 scale-110";
  const inactiveClass = "text-neutral-600";
  const path = location.pathname;

  if (path === '/vendor-view' || path.startsWith('/estimate/')) return null;

  return (
    <nav className="fixed bottom-0 left-0 right-0 glass border-t border-white/5 pb-safe pt-3 px-4 flex justify-between items-center z-[110] h-[var(--nav-height)] max-w-[448px] mx-auto">
      {[
        { path: '/', icon: CarIcon, label: 'АВТО' },
        { path: '/stats', icon: BarChart3, label: 'СТАТС' },
        { path: '/contacts', icon: Users, label: 'БАЗА' },
      ].map((item) => {
        const isActive = path === item.path || (item.path !== '/' && path.startsWith(item.path));
        return (
          <Link key={item.path} to={item.path} className={`flex flex-col items-center gap-1.5 transition-all active-scale \${isActive ? activeClass : inactiveClass}`}>
            <item.icon size={22} strokeWidth={isActive ? 2.5 : 2} />
            <span className="text-[8px] font-black uppercase tracking-[0.1em]">{item.label}</span>
          </Link>
        );
      })}
    </nav>
  );
};

const App: React.FC = () => {
  const [ready, setReady] = useState(false);
  useEffect(() => { db.init().then(() => setReady(true)); }, []);
  if (!ready) return null;

  return (
    <HashRouter>
      <GlobalStyles />
      <div className="app-container">
        <main className="flex-1 relative w-full overflow-hidden">
          <Routes>
            <Route path="/" element={<Tasks />} />
            <Route path="/new" element={<NewOrder />} />
            <Route path="/car/:id" element={<CarDetail />} />
            <Route path="/part/:id" element={<PartDetail />} />
            <Route path="/contacts" element={<Contacts />} />
            <Route path="/stats" element={<Statistics />} />
            <Route path="/vendor-view" element={<VendorSlider />} />
            <Route path="/estimate/:id" element={<EstimateView />} />
            <Route path="/settings" element={<Settings />} />
          </Routes>
        </main>
        <BottomNav />
      </div>
    </HashRouter>
  );
};

export default App;
EOF

# 4. Screens
cat <<'EOF' > screens/Tasks.tsx
import React, { useEffect, useState, useCallback, useMemo } from 'react';
import { useNavigate } from 'react-router-dom';
import { db } from '../db';
import { Car, Part, Offer } from '../types';
import { Plus, Trash2, Car as CarIcon, Archive, Clock, ArrowDownWideNarrow, ArrowDownAz, Trash, RefreshCw, Presentation, Settings, X, ChevronRight } from 'lucide-react';

type CarWithProgress = Car & { partsCount: number; foundCount: number; };
type ViewMode = 'all' | 'archive' | 'trash';
type SortMode = 'date' | 'priority' | 'make';

const CarCard: React.FC<{ 
  car: CarWithProgress; 
  onDelete: (id: string) => void; 
  onClick: () => void;
  onRestore?: (id: string) => void;
}> = ({ car, onDelete, onClick, onRestore }) => {
  const [confirmDelete, setConfirmDelete] = useState(false);

  const getAgeGlow = () => {
    if (car.status !== 'in_progress') return 'border-white/5';
    const hours = (Date.now() - car.createdAt) / (1000 * 60 * 60);
    if (hours < 24) return 'border-green-500/30';
    if (hours < 48) return 'border-amber-500/30';
    return 'border-red-500/30';
  };

  const getPriorityTag = () => {
    const colors = { high: 'bg-red-500', medium: 'bg-amber-500', low: 'bg-blue-500' };
    return colors[car.priority] || 'bg-neutral-500';
  };

  const progress = car.partsCount > 0 ? (car.foundCount / car.partsCount) * 100 : 0;
  const hoursSince = Math.floor((Date.now() - car.createdAt) / (1000 * 60 * 60));

  return (
    <div 
      onClick={onClick}
      className={`relative bg-neutral-900/40 border transition-all duration-300 p-4 pl-6 rounded-[2rem] flex items-center gap-4 active-scale shadow-xl overflow-hidden \${getAgeGlow()} \${confirmDelete ? 'border-red-500 ring-2 ring-red-500/20' : ''}`}
    >
      <div className={`absolute left-0 top-0 bottom-0 w-1.5 \${getPriorityTag()}`} />
      <div className="w-16 h-16 rounded-2xl overflow-hidden bg-neutral-950 shrink-0 border border-white/10 shadow-inner">
        {car.media && car.media[0] ? (
          <img src={car.media[0]} className="w-full h-full object-cover" />
        ) : (
          <div className="w-full h-full flex items-center justify-center text-neutral-800"><CarIcon size={24} /></div>
        )}
      </div>
      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2 mb-1">
          <span className="bg-amber-500 text-black text-[8px] font-black px-1.5 py-0.5 rounded uppercase">{car.year}</span>
          <h3 className="text-sm font-black text-white truncate uppercase">{car.make} {car.model}</h3>
        </div>
        <div className="flex items-center justify-between mb-1.5">
           <span className="text-neutral-500 text-[9px] font-black uppercase truncate">{car.clientName || 'Без имени'}</span>
           <div className="flex items-center gap-2">
             <span className="text-neutral-600 text-[8px] font-bold uppercase">{hoursSince}ч</span>
             <span className={`\${car.foundCount > 0 ? 'text-green-500' : 'text-neutral-600'} text-[9px] font-black`}>
               {car.foundCount}/{car.partsCount}
             </span>
           </div>
        </div>
        <div className="w-full h-1 bg-neutral-800 rounded-full overflow-hidden">
           <div className={`h-full transition-all duration-500 \${car.foundCount === car.partsCount ? 'bg-green-500' : 'bg-amber-500'}`} style={{ width: `\${progress}%` }} />
        </div>
      </div>
      <div className="flex flex-col gap-1">
        {car.status === 'trash' ? (
           <button onClick={(e) => { e.stopPropagation(); onRestore?.(car.id); }} className="w-10 h-10 flex items-center justify-center rounded-xl bg-green-500/10 text-green-500"><RefreshCw size={18} /></button>
        ) : (
          <button onClick={(e) => { e.stopPropagation(); confirmDelete ? onDelete(car.id) : setConfirmDelete(true); }} className={`w-10 h-10 flex items-center justify-center rounded-xl transition-all \${confirmDelete ? 'bg-red-600 text-white shadow-lg' : 'text-neutral-800'}`}><Trash2 size={18} /></button>
        )}
      </div>
    </div>
  );
};

const Tasks: React.FC = () => {
  const [cars, setCars] = useState<CarWithProgress[]>([]);
  const [viewMode, setViewMode] = useState<ViewMode>('all');
  const [sortMode, setSortMode] = useState<SortMode>('date');
  const [showVendorSelector, setShowVendorSelector] = useState(false);
  const navigate = useNavigate();

  const loadData = useCallback(async () => {
    const allCars = await db.getAll<Car>('cars');
    const allParts = await db.getAll<Part>('parts');
    const allOffers = await db.getAll<Offer>('offers');
    setCars(allCars.map(car => {
      const carParts = allParts.filter(p => p.carId === car.id);
      const foundCount = carParts.filter(p => allOffers.some(o => o.partId === p.id)).length;
      return { ...car, partsCount: carParts.length, foundCount };
    }));
  }, []);

  useEffect(() => { loadData(); }, [loadData]);

  const filteredCars = useMemo(() => {
    return cars.filter(car => {
      if (viewMode === 'all') return car.status === 'in_progress';
      if (viewMode === 'archive') return car.status === 'completed' || car.status === 'cancelled';
      if (viewMode === 'trash') return car.status === 'trash';
      return false;
    }).sort((a, b) => {
      if (sortMode === 'date') return b.createdAt - a.createdAt;
      if (sortMode === 'make') return a.make.localeCompare(b.make);
      if (sortMode === 'priority') {
        const pMap = { high: 0, medium: 1, low: 2 };
        return (pMap[a.priority] ?? 2) - (pMap[b.priority] ?? 2);
      }
      return 0;
    });
  }, [cars, viewMode, sortMode]);

  const activeMakes = useMemo(() => {
    const active = cars.filter(c => c.status === 'in_progress' && c.partsCount > c.foundCount);
    const makes = active.map(c => c.make.toUpperCase());
    return Array.from(new Set(makes)).sort();
  }, [cars]);

  return (
    <div className="flex flex-col h-full bg-black">
      <header className="p-6 pt-safe shrink-0 glass border-b border-white/5 z-20">
        <div className="flex justify-between items-start mb-6">
          <div className="flex items-center gap-4">
             <button onClick={() => navigate('/settings')} className="p-2.5 bg-neutral-900 rounded-xl text-neutral-400 active-scale border border-white/5"><Settings size={22} /></button>
             <h1 className="text-3xl font-black text-white tracking-tighter uppercase leading-none">Заказы</h1>
          </div>
          {activeMakes.length > 0 && (
             <button onClick={() => setShowVendorSelector(true)} className="bg-amber-500 text-black px-3 py-2 rounded-xl flex items-center gap-2 active-scale shadow-lg border-2 border-black"><Presentation size={18} strokeWidth={2.5} /><span className="text-[10px] font-black uppercase">Продавцу</span></button>
          )}
        </div>
        <div className="flex bg-neutral-950 p-1 rounded-2xl border border-white/5 mb-4">
          {['all', 'archive', 'trash'].map(id => (
            <button key={id} onClick={() => setViewMode(id as ViewMode)} className={`flex-1 py-2.5 rounded-xl text-[9px] font-black uppercase transition-all active-scale \${viewMode === id ? 'bg-amber-500 text-black shadow-lg' : 'text-neutral-500'}`}>{id === 'all' ? 'В РАБОТЕ' : id === 'archive' ? 'АРХИВ' : 'КОРЗИНА'}</button>
          ))}
        </div>
        <div className="flex gap-2 overflow-x-auto no-scrollbar pb-1">
          {[{ id: 'date', label: 'Дата', icon: Clock }, { id: 'priority', label: 'Приоритет', icon: ArrowDownWideNarrow }, { id: 'make', label: 'Марка А-Я', icon: ArrowDownAz }].map(sort => (
            <button key={sort.id} onClick={() => setSortMode(sort.id as SortMode)} className={`flex items-center gap-2 px-4 py-2 rounded-xl text-[8px] font-black uppercase border transition-all whitespace-nowrap active-scale \${sortMode === sort.id ? 'bg-white/10 text-white border-white/20' : 'bg-transparent text-neutral-600 border-white/5'}`}><sort.icon size={12} />{sort.label}</button>
          ))}
        </div>
      </header>
      <div className="scroll-container no-scrollbar p-6 space-y-4 pb-40">
        {filteredCars.length === 0 ? (
          <div className="text-center py-20 opacity-20 flex flex-col items-center"><Archive size={48} className="mb-4 text-neutral-700" /><p className="font-black uppercase tracking-widest text-[9px] text-white">Ничего не найдено</p></div>
        ) : (
          filteredCars.map(car => <CarCard key={car.id} car={car} onDelete={(id) => db.trashCar(id).then(loadData)} onRestore={(id) => db.put('cars', { ...car, status: 'in_progress' }).then(loadData)} onClick={() => navigate(`/car/\${car.id}`)} />)
        )}
      </div>
      <div className="fixed right-6 bottom-24 z-[90]"><button onClick={() => navigate('/new')} className="w-16 h-16 bg-amber-500 rounded-2xl shadow-2xl flex items-center justify-center text-black active-scale border-4 border-black"><Plus size={32} strokeWidth={3} /></button></div>
      {showVendorSelector && (
        <div className="fixed inset-0 z-[500] bg-black/95 backdrop-blur-2xl flex items-end justify-center animate-fadeIn" onClick={() => setShowVendorSelector(false)}>
           <div className="w-full bg-neutral-900 border-t border-white/10 rounded-t-[3rem] p-8 pb-safe shadow-2xl animate-modalUp" onClick={e => e.stopPropagation()}>
              <div className="flex justify-between items-center mb-8"><h2 className="text-2xl font-black text-white uppercase tracking-tighter">Выберите марку</h2><button onClick={() => setShowVendorSelector(false)} className="w-10 h-10 bg-white/5 rounded-full flex items-center justify-center text-white"><X size={24}/></button></div>
              <div className="grid grid-cols-1 gap-3 max-h-[60vh] overflow-y-auto no-scrollbar pb-10">
                 <button onClick={() => navigate('/vendor-view?make=ALL')} className="w-full p-6 bg-amber-500 rounded-3xl flex items-center justify-between text-black active-scale"><span className="text-lg font-black uppercase">ВСЕ МАРКИ ({activeMakes.length})</span><ChevronRight size={20} /></button>
                 {activeMakes.map(make => <button key={make} onClick={() => navigate(`/vendor-view?make=\${encodeURIComponent(make)}`)} className="w-full p-6 bg-white/5 rounded-3xl flex items-center justify-between text-white border border-white/5 active-scale"><span className="text-lg font-black uppercase">{make}</span><ChevronRight size={20} className="text-neutral-600" /></button>)}
              </div>
           </div>
        </div>
      )}
    </div>
  );
};
export default Tasks;
EOF

cat <<'EOF' > screens/NewOrder.tsx
import React, { useState, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import { db } from '../db';
import { ArrowLeft, Camera, X, Loader2, Plus, Trash2, ChevronDown, Check } from 'lucide-react';

interface PartDraft { id: string; name: string; photos: string[]; }
const MAKES = ["BMW", "MERCEDES-BENZ", "AUDI", "LEXUS", "TOYOTA", "LAND ROVER", "PORSCHE", "VOLKSWAGEN", "HYUNDAI", "KIA", "NISSAN", "FORD", "TESLA", "ДРУГОЕ"];
const SOURCES = ["INSTAGRAM", "TIKTOK", "FACEBOOK", "TELEGRAM", "WHATSAPP", "ДРУГОЕ"];

const NewOrder: React.FC = () => {
  const navigate = useNavigate();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const carPhotoInputRef = useRef<HTMLInputElement>(null);
  const [isProcessing, setIsProcessing] = useState(false);
  const [activePartId, setActivePartId] = useState<string | null>(null);
  const [carForm, setCarForm] = useState({ make: '', model: '', year: '', vin: '', priority: 'low' as 'low' | 'medium' | 'high', clientName: '', clientSource: '' });
  const [carPhotos, setCarPhotos] = useState<string[]>([]);
  const [partNameInput, setPartNameInput] = useState('');
  const [parts, setParts] = useState<PartDraft[]>([]);
  const [showMakePicker, setShowMakePicker] = useState(false);
  const [showSourcePicker, setShowSourcePicker] = useState(false);

  const handleSave = async () => {
    if (!carForm.make || !carForm.model || parts.length === 0) { alert('Заполните данные и добавьте детали'); return; }
    const carId = crypto.randomUUID();
    await db.put('cars', { ...carForm, id: carId, status: 'in_progress', media: carPhotos, createdAt: Date.now() });
    for (const p of parts) await db.put('parts', { id: crypto.randomUUID(), carId, name: p.name, status: 'active', referenceMedia: p.photos });
    navigate(`/car/\${carId}`);
  };

  const processFiles = (files: FileList | null, callback: (photos: string[]) => void) => {
    if (!files) return;
    setIsProcessing(true);
    let count = 0;
    const results: string[] = [];
    Array.from(files).forEach(f => {
      const r = new FileReader();
      r.onloadend = () => {
        results.push(r.result as string);
        if (++count === files.length) { callback(results); setIsProcessing(false); setActivePartId(null); }
      };
      r.readAsDataURL(f);
    });
  };

  return (
    <div className="flex flex-col h-full bg-black">
      <header className="p-4 glass border-b border-white/10 pt-safe flex items-center gap-4 shadow-lg shrink-0">
        <button onClick={() => navigate('/')} className="p-3 bg-neutral-900 rounded-2xl text-neutral-400 border border-white/5 active-scale shadow-inner"><ArrowLeft size={20} /></button>
        <h1 className="text-lg font-black uppercase tracking-tight text-white">Новый заказ</h1>
      </header>
      <div className="scroll-container no-scrollbar p-6 space-y-10 pb-40">
        <section className="space-y-4">
            <label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2">ПРИОРИТЕТ</label>
            <div className="flex gap-2">
                {['low', 'medium', 'high'].map(p => (
                    <button key={p} type="button" onClick={() => setCarForm({...carForm, priority: p as any})} className={`flex-1 py-4 rounded-2xl border-2 font-black text-[10px] uppercase transition-all active-scale \${carForm.priority === p ? 'bg-white text-black border-white' : 'bg-neutral-900 text-neutral-500 border-white/5'}`}>{p === 'low' ? 'НИЗКИЙ' : p === 'medium' ? 'СРЕДНИЙ' : 'ВЫСОКИЙ'}</button>
                ))}
            </div>
        </section>
        <section className="space-y-4">
            <label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2">КЛИЕНТ</label>
            <div className="grid grid-cols-1 gap-4">
                <input type="text" placeholder="ИМЯ" className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase outline-none focus:border-amber-500 text-[16px] shadow-inner" value={carForm.clientName} onChange={e => setCarForm({...carForm, clientName: e.target.value})} />
                <button type="button" onClick={() => setShowSourcePicker(true)} className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase text-left flex justify-between items-center text-[16px]"><span>{carForm.clientSource || "ИСТОЧНИК"}</span><ChevronDown size={18} /></button>
            </div>
        </section>
        <section className="space-y-4">
          <label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2">АВТОМОБИЛЬ</label>
          <div className="grid grid-cols-2 gap-4">
            <button type="button" onClick={() => setShowMakePicker(true)} className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase text-left flex justify-between items-center text-[16px]"><span>{carForm.make || "МАРКА"}</span><ChevronDown size={18} /></button>
            <input type="text" placeholder="МОДЕЛЬ" className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase outline-none focus:border-amber-500 text-[16px] shadow-inner" value={carForm.model} onChange={e => setCarForm({...carForm, model: e.target.value.toUpperCase()})} />
          </div>
          <div className="grid grid-cols-[100px_1fr] gap-4">
            <input type="number" placeholder="ГОД" className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold outline-none focus:border-amber-500 text-[16px] shadow-inner" value={carForm.year} onChange={e => setCarForm({...carForm, year: e.target.value})} />
            <input type="text" placeholder="VIN КОД" className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase outline-none focus:border-amber-500 text-[16px] shadow-inner" value={carForm.vin} onChange={e => setCarForm({...carForm, vin: e.target.value.toUpperCase()})} />
          </div>
        </section>
        <section className="space-y-4">
          <label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2">ФОТО / ТЕХПАСПОРТ</label>
          <div className="flex gap-4 overflow-x-auto no-scrollbar pb-1">
            {carPhotos.map((img, i) => (
              <div key={i} className="w-24 h-24 rounded-2xl overflow-hidden shrink-0 border border-white/10 relative"><img src={img} className="w-full h-full object-cover" /><button onClick={() => setCarPhotos(p => p.filter((_, idx) => idx !== i))} className="absolute top-1 right-1 bg-black/50 p-1 rounded-lg text-white"><X size={14}/></button></div>
            ))}
            <button onClick={() => carPhotoInputRef.current?.click()} className="w-24 h-24 rounded-2xl border-2 border-dashed border-white/5 flex flex-col items-center justify-center text-neutral-700 bg-neutral-900 active-scale shrink-0">{isProcessing && !activePartId ? <Loader2 className="animate-spin text-amber-500" /> : <Camera size={32} />}</button>
          </div>
          <input ref={carPhotoInputRef} type="file" accept="image/*" multiple className="hidden" onChange={(e) => processFiles(e.target.files, (res) => setCarPhotos([...carPhotos, ...res]))} />
        </section>
        <section className="space-y-4">
          <label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2">ДЕТАЛИ</label>
          <div className="flex gap-3">
            <input type="text" placeholder="НАЗВАНИЕ..." className="flex-1 bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase outline-none focus:border-amber-500 text-[16px] shadow-inner" value={partNameInput} onChange={e => setPartNameInput(e.target.value)} onKeyDown={e => e.key === 'Enter' && partNameInput.trim() && (setParts([...parts, {id: crypto.randomUUID(), name: partNameInput.toUpperCase(), photos: []}]), setPartNameInput(''))} />
            <button onClick={() => partNameInput.trim() && (setParts([...parts, {id: crypto.randomUUID(), name: partNameInput.toUpperCase(), photos: []}]), setPartNameInput(''))} className="bg-amber-500 text-black w-14 h-14 rounded-2xl active-scale flex items-center justify-center shrink-0 border-2 border-black"><Plus/></button>
          </div>
          <div className="space-y-4">
            {parts.map(p => (
              <div key={p.id} className="bg-neutral-900/40 p-6 rounded-[2rem] border border-white/5 space-y-4">
                <div className="flex justify-between items-center"><span className="font-black text-sm uppercase truncate text-white">{p.name}</span><button onClick={() => setParts(parts.filter(i => i.id !== p.id))} className="text-neutral-700 active-scale"><Trash2 size={20}/></button></div>
                <div className="flex gap-3 overflow-x-auto no-scrollbar">
                  {p.photos.map((img, i) => <div key={i} className="w-20 h-20 rounded-xl overflow-hidden shrink-0"><img src={img} className="w-full h-full object-cover" /></div>)}
                  <button onClick={() => { setActivePartId(p.id); fileInputRef.current?.click(); }} className="w-20 h-20 rounded-xl border-2 border-dashed border-white/5 flex items-center justify-center text-neutral-800 bg-neutral-900 active-scale shrink-0">{isProcessing && activePartId === p.id ? <Loader2 className="animate-spin text-amber-500" /> : <Camera size={24}/>}</button>
                </div>
              </div>
            ))}
          </div>
        </section>
        <button onClick={handleSave} className="w-full h-18 bg-amber-500 text-black font-black text-xl rounded-2xl shadow-2xl border-4 border-black uppercase py-4 active-scale transition-all">Создать заказ</button>
      </div>
      {showMakePicker && (
        <div className="fixed inset-0 z-[500] bg-black/95 backdrop-blur-2xl flex items-end justify-center animate-fadeIn" onClick={() => setShowMakePicker(false)}>
           <div className="w-full bg-neutral-900 border-t border-white/10 rounded-t-[3rem] p-8 pb-safe shadow-2xl animate-modalUp max-h-[85vh] flex flex-col" onClick={e => e.stopPropagation()}>
              <div className="flex justify-between items-center mb-6 shrink-0"><h2 className="text-xl font-black text-white uppercase tracking-tighter">Выберите марку</h2><button onClick={() => setShowMakePicker(false)} className="w-10 h-10 bg-white/5 rounded-full flex items-center justify-center text-white"><X size={24}/></button></div>
              <div className="grid grid-cols-1 gap-2 overflow-y-auto no-scrollbar pb-10">
                 {MAKES.map(m => <button key={m} onClick={() => { setCarForm({...carForm, make: m}); setShowMakePicker(false); }} className={`w-full p-5 rounded-2xl flex items-center justify-between font-black uppercase \${carForm.make === m ? 'bg-amber-500 text-black shadow-lg' : 'bg-white/5 text-white'}`}>{m}{carForm.make === m && <Check size={20} />}</button>)}
              </div>
           </div>
        </div>
      )}
      {showSourcePicker && (
        <div className="fixed inset-0 z-[500] bg-black/95 backdrop-blur-2xl flex items-end justify-center animate-fadeIn" onClick={() => setShowSourcePicker(false)}>
           <div className="w-full bg-neutral-900 border-t border-white/10 rounded-t-[3rem] p-8 pb-safe shadow-2xl animate-modalUp" onClick={e => e.stopPropagation()}>
              <div className="flex justify-between items-center mb-6"><h2 className="text-xl font-black text-white uppercase tracking-tighter">Источник</h2><button onClick={() => setShowSourcePicker(false)} className="w-10 h-10 bg-white/5 rounded-full flex items-center justify-center text-white"><X size={24}/></button></div>
              <div className="grid grid-cols-1 gap-2">{SOURCES.map(s => <button key={s} onClick={() => { setCarForm({...carForm, clientSource: s}); setShowSourcePicker(false); }} className={`w-full p-5 rounded-2xl flex items-center justify-between font-black uppercase \${carForm.clientSource === s ? 'bg-amber-500 text-black shadow-lg' : 'bg-white/5 text-white'}`}>{s}{carForm.clientSource === s && <Check size={20} />}</button>)}</div>
           </div>
        </div>
      )}
      <input ref={fileInputRef} type="file" accept="image/*" multiple className="hidden" onChange={(e) => processFiles(e.target.files, (res) => setParts(parts.map(p => p.id === activePartId ? { ...p, photos: [...p.photos, ...res] } : p)))} />
    </div>
  );
};
export default NewOrder;
EOF

cat <<'EOF' > screens/CarDetail.tsx
import React, { useEffect, useState, useMemo, useRef } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { db } from '../db';
import { Car, Part, Offer, AppConfig } from '../types';
import { ArrowLeft, Plus, X, User, MessageSquare, CheckCircle2, XCircle, ChevronRight, Layers, Presentation, Copy, Check, Camera, Loader2, TrendingUp, Coins } from 'lucide-react';

const CarDetail: React.FC = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  const [car, setCar] = useState<Car | null>(null);
  const [parts, setParts] = useState<(Part & { offers: Offer[] })[]>([]);
  const [config, setConfig] = useState<AppConfig | null>(null);
  const [isAddingPart, setIsAddingPart] = useState(false);
  const [newPartName, setNewPartName] = useState('');
  const [newPartPhotos, setNewPartPhotos] = useState<string[]>([]);
  const [isProcessing, setIsProcessing] = useState(false);
  const [showArchiveModal, setShowArchiveModal] = useState<'completed' | 'cancelled' | null>(null);
  const [copyFeedback, setCopyFeedback] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);

  const loadData = async () => {
    if (!id) return;
    const carData = await db.getById<Car>('cars', id);
    if (!carData) return;
    setCar(carData);
    const allParts = await db.getAll<Part>('parts');
    const allOffers = await db.getAll<Offer>('offers');
    setParts(allParts.filter(p => p.carId === id).map(p => ({ ...p, offers: allOffers.filter(o => o.partId === p.id) })));
    setConfig(await db.getConfig());
  };

  useEffect(() => { loadData(); }, [id]);

  const copyVin = () => {
    if (car?.vin) { navigator.clipboard.writeText(car.vin); setCopyFeedback(true); setTimeout(() => setCopyFeedback(false), 2000); }
  };

  const processFiles = (files: FileList | null) => {
    if (!files) return;
    setIsProcessing(true);
    let count = 0;
    const results: string[] = [];
    Array.from(files).forEach(f => {
      const r = new FileReader();
      r.onloadend = () => {
        results.push(r.result as string);
        if (++count === files.length) { setNewPartPhotos(prev => [...prev, ...results]); setIsProcessing(false); }
      };
      r.readAsDataURL(f);
    });
  };

  const groupedDisplay = useMemo(() => {
    const displayedPartIds = new Set<string>();
    const results: any[] = [];
    parts.forEach(p => {
      if (displayedPartIds.has(p.id)) return;
      const bestOffer = p.offers[0];
      if (bestOffer?.bundleId) {
        const bundleParts = parts.filter(bp => bp.offers.some(bo => bo.bundleId === bestOffer.bundleId));
        bundleParts.forEach(bp => displayedPartIds.add(bp.id));
        results.push({ type: 'bundle', id: bestOffer.bundleId, parts: bundleParts, offer: bestOffer, price: bestOffer.costPrice });
      } else {
        results.push({ type: 'single', part: p });
        displayedPartIds.add(p.id);
      }
    });
    return results;
  }, [parts]);

  const currentProfitInfo = useMemo(() => {
    if (!config || !car) return { profit: 0, markup: 0 };
    if (car.status !== 'in_progress') return { profit: car.profit || 0, markup: 0 };
    let costSum = 0;
    groupedDisplay.forEach(g => {
      const price = parseFloat(g.type === 'bundle' ? g.offer.costPrice : g.part.offers[0]?.costPrice) || 0;
      costSum += price;
    });
    return { profit: Math.ceil(costSum * (config.defaultMarkup / 100)), markup: config.defaultMarkup };
  }, [groupedDisplay, config, car]);

  const handleArchive = async (reason: string) => {
    if (!car || !config) return;
    let costTotal = 0; let saleTotal = 0;
    groupedDisplay.forEach(g => {
      const cost = parseFloat(g.type === 'bundle' ? g.offer.costPrice : g.part.offers[0]?.costPrice) || 0;
      if (cost > 0) { costTotal += cost; saleTotal += Math.ceil(cost * (1 + config.defaultMarkup / 100)); }
    });
    const finalProfit = saleTotal - costTotal;
    await db.put('cars', { ...car, status: showArchiveModal!, archiveReason: reason, profit: finalProfit > 0 ? finalProfit : 0, totalOrderSumAED: saleTotal });
    setShowArchiveModal(null); navigate('/');
  };

  if (!car || !config) return null;

  return (
    <div className="flex flex-col h-full bg-black relative">
      <header className="p-4 glass border-b border-white/10 pt-safe shrink-0 flex items-center justify-between z-20">
        <div className="flex items-center gap-4">
          <button onClick={() => navigate('/')} className="p-2.5 bg-neutral-900 rounded-xl text-neutral-400 border border-white/5 shadow-inner"><ArrowLeft size={20} /></button>
          <div className="min-w-0">
            <h1 className="text-base font-black uppercase text-white truncate">{car.make} {car.model}</h1>
            <p className="text-amber-500 text-[9px] font-black uppercase tracking-widest mt-1">{car.year}</p>
          </div>
        </div>
        <button onClick={copyVin} className={`flex items-center gap-2 px-3 py-2 rounded-xl transition-all \${copyFeedback ? 'bg-green-500 text-black' : 'bg-neutral-900 text-neutral-400 border border-white/5'}`}>
          <div className="text-right"><p className="text-[7px] font-black uppercase opacity-60">VIN</p><p className="text-[10px] font-black tracking-widest uppercase">{car.vin || '—'}</p></div>
          {copyFeedback ? <Check size={14} /> : <Copy size={14} />}
        </button>
        <div className="flex gap-2 ml-2">
           {car.status === 'in_progress' ? (
             <><button onClick={() => setShowArchiveModal('completed')} className="w-10 h-10 bg-green-500/10 text-green-500 rounded-xl flex items-center justify-center"><CheckCircle2 size={20} /></button><button onClick={() => setShowArchiveModal('cancelled')} className="w-10 h-10 bg-red-500/10 text-red-500 rounded-xl flex items-center justify-center"><XCircle size={20} /></button></>
           ) : (<div className="bg-amber-500 text-black px-3 py-1 rounded-lg text-[8px] font-black uppercase">{car.status}</div>)}
        </div>
      </header>
      <div className="scroll-container no-scrollbar p-5 space-y-4 pb-48">
        <div className="flex flex-col gap-3">
          <div className="bg-neutral-900/40 border border-white/5 p-4 rounded-3xl flex justify-between items-center">
             <div className="flex items-center gap-2"><User size={14} className="text-amber-500"/><span className="text-[10px] font-black uppercase text-white truncate max-w-[150px]">{car.clientName || 'БЕЗ ИМЕНИ'}</span></div>
             <div className="flex items-center gap-2"><MessageSquare size={14} className="text-amber-500"/><span className="text-[10px] font-black uppercase text-white">{car.clientSource || '—'}</span></div>
          </div>
          <div className="bg-neutral-900 border border-white/10 p-5 rounded-[2rem] flex items-center justify-between shadow-2xl relative overflow-hidden">
             <div className="absolute top-0 right-0 p-4 opacity-5"><TrendingUp size={60} /></div>
             <div className="flex flex-col"><p className="text-[8px] font-black text-neutral-600 uppercase tracking-widest mb-1 flex items-center gap-1.5"><Coins size={10} /> {car.status === 'in_progress' ? `МОЙ ДОХОД (\${currentProfitInfo.markup}%)` : 'ИТОГОВАЯ ПРИБЫЛЬ'}</p><h2 className="text-2xl font-black text-white tracking-tighter leading-none">{currentProfitInfo.profit.toLocaleString()} <span className="text-xs opacity-40">AED</span></h2></div>
             <div className="px-4 py-2 bg-amber-500/10 rounded-xl border border-amber-500/20"><span className="text-amber-500 font-black text-[10px] uppercase">DUBAI SPARES</span></div>
          </div>
        </div>
        {car.status === 'in_progress' && (
           <button onClick={() => navigate(`/estimate/\${car.id}`)} className="w-full bg-amber-500 text-black py-6 rounded-[2.5rem] flex items-center justify-center gap-4 font-black uppercase text-xs active-scale shadow-2xl border-4 border-black"><Presentation size={20} /> Смета (скриншот)</button>
        )}
        <div className="space-y-3">
          <p className="text-[9px] font-black text-neutral-700 uppercase tracking-[0.3em] ml-2 mt-4">СОСТАВ ЗАКАЗА</p>
          {groupedDisplay.map((item) => (
            item.type === 'bundle' ? (
              <div key={item.id} onClick={() => navigate(`/part/\${item.parts[0].id}`)} className="bg-amber-500 p-6 rounded-[2.5rem] border-4 border-black shadow-2xl active-scale">
                 <div className="flex justify-between items-start mb-4"><div className="flex items-center gap-2 bg-black text-amber-500 px-3 py-1.5 rounded-full"><Layers size={14} strokeWidth={3}/><span className="text-[9px] font-black uppercase tracking-widest">КОМПЛЕКТ</span></div><p className="text-2xl font-black text-black leading-none">{item.price} AED</p></div>
                 <div className="space-y-1.5 mb-4">{item.parts.map((p: any) => (<p key={p.id} className="text-black font-black text-sm uppercase leading-tight truncate tracking-tight">/ {p.name}</p>))}</div>
              </div>
            ) : (
              <div key={item.part.id} onClick={() => navigate(`/part/\${item.part.id}`)} className="bg-neutral-900 border border-white/5 p-6 rounded-3xl flex items-center justify-between active-scale shadow-lg overflow-hidden">
                <div className="flex items-center gap-4 min-w-0 pr-4">
                  <div className="w-12 h-12 rounded-xl bg-neutral-950 shrink-0 border border-white/5 overflow-hidden">
                     {item.part.referenceMedia?.[0] ? <img src={item.part.referenceMedia[0]} className="w-full h-full object-cover" /> : <div className="w-full h-full flex items-center justify-center opacity-20"><Plus size={14}/></div>}
                  </div>
                  <div className="min-w-0"><h3 className="text-base font-black text-white uppercase truncate tracking-tight">{item.part.name}</h3><div className="flex items-center gap-2 mt-0.5">{item.part.offers.length > 0 ? <span className="text-green-500 font-black text-[11px] tracking-widest">{item.part.offers[0].costPrice} AED</span> : <span className="text-neutral-700 font-black text-[9px] uppercase tracking-widest">В ПОИСКЕ...</span>}</div></div>
                </div>
                <ChevronRight size={20} className="text-neutral-800"/>
              </div>
            )
          ))}
        </div>
      </div>
      <div className="action-bar-fixed">
         {isAddingPart ? (
           <div className="bg-neutral-900 p-6 rounded-[3rem] border border-white/10 shadow-2xl space-y-6 animate-modalUp pointer-events-auto backdrop-blur-2xl">
              <div className="flex justify-between items-center mb-2 px-2"><p className="text-[10px] font-black text-amber-500 uppercase tracking-widest">НОВАЯ ДЕТАЛЬ</p><button onClick={() => { setIsAddingPart(false); setNewPartPhotos([]); }} className="text-neutral-600"><X size={20}/></button></div>
              <input autoFocus type="text" placeholder="ИМЯ ДЕТАЛИ" className="w-full bg-black border border-white/10 rounded-2xl px-6 py-5 text-white font-black uppercase outline-none focus:border-amber-500 text-[16px] shadow-inner" value={newPartName} onChange={e => setNewPartName(e.target.value)} onKeyDown={e => e.key === 'Enter' && newPartName.trim() && (db.put('parts', { id: crypto.randomUUID(), carId: id!, name: newPartName.toUpperCase(), status: 'active', referenceMedia: newPartPhotos }).then(() => {setNewPartName('');setNewPartPhotos([]);setIsAddingPart(false);loadData();}))} />
              <div className="flex gap-3 overflow-x-auto no-scrollbar py-2 px-1">
                 {newPartPhotos.map((img, i) => (<div key={i} className="w-16 h-16 rounded-xl border border-white/10 overflow-hidden shrink-0 relative"><img src={img} className="w-full h-full object-cover" /><button onClick={() => setNewPartPhotos(prev => prev.filter((_, idx) => idx !== i))} className="absolute top-0.5 right-0.5 bg-black/50 p-1 rounded-md text-white"><X size={10}/></button></div>))}
                 <button onClick={() => fileInputRef.current?.click()} className="w-16 h-16 rounded-xl border-2 border-dashed border-white/5 flex items-center justify-center text-neutral-700 bg-black active-scale shrink-0">{isProcessing ? <Loader2 className="animate-spin text-amber-500" /> : <Camera size={20}/>}</button>
              </div>
              <button onClick={() => newPartName.trim() && db.put('parts', { id: crypto.randomUUID(), carId: id!, name: newPartName.toUpperCase(), status: 'active', referenceMedia: newPartPhotos }).then(() => {setNewPartName('');setNewPartPhotos([]);setIsAddingPart(false);loadData();})} className="w-full py-5 bg-amber-500 text-black rounded-2xl font-black border-4 border-black active-scale uppercase text-sm">ДОБАВИТЬ В ЗАКАЗ</button>
              <input ref={fileInputRef} type="file" accept="image/*" multiple className="hidden" onChange={(e) => processFiles(e.target.files)} />
           </div>
         ) : car.status === 'in_progress' && (
           <button onClick={() => setIsAddingPart(true)} className="w-full h-18 bg-amber-500 text-black rounded-2xl flex items-center justify-center gap-3 font-black text-lg shadow-2xl active-scale border-4 border-black uppercase pointer-events-auto"><Plus size={28} strokeWidth={4} /> Добавить деталь</button>
         )}
      </div>
      {showArchiveModal && (
        <div className="fixed inset-0 z-[300] bg-black/95 backdrop-blur-3xl flex items-end justify-center animate-fadeIn" onClick={() => setShowArchiveModal(null)}>
          <div className="w-full bg-neutral-900 border-t border-white/10 rounded-t-[4rem] p-10 pb-16 space-y-8 animate-modalUp shadow-2xl" onClick={e => e.stopPropagation()}>
            <h2 className="text-2xl font-black uppercase text-white tracking-tighter">СТАТУС ЗАКАЗА</h2>
            <div className="grid grid-cols-1 gap-4">
              {['Продано / Сделка', 'Клиент отказался', 'Не нашли', 'Другое'].map(reason => (
                <button key={reason} onClick={() => handleArchive(reason)} className="w-full py-6 px-8 rounded-[2rem] bg-black/40 border border-white/5 text-left text-sm font-black uppercase text-white active-scale flex justify-between items-center transition-colors hover:bg-amber-500/10">{reason} <ChevronRight size={20} className="text-neutral-700"/></button>
              ))}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
export default CarDetail;
EOF

cat <<'EOF' > screens/PartDetail.tsx
import React, { useEffect, useState, useRef } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { db } from '../db';
import { Part, Car, Offer, AppConfig, Contact } from '../types';
import { ArrowLeft, Phone, MessageSquare, Camera, X, Loader2, Plus, MapPin, Navigation, Coins, Trash2, Store, Check, Copy, ChevronRight } from 'lucide-react';

const PartDetail: React.FC = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  const [part, setPart] = useState<Part | null>(null);
  const [car, setCar] = useState<Car | null>(null);
  const [offers, setOffers] = useState<Offer[]>([]);
  const [config, setConfig] = useState<AppConfig | null>(null);
  const [contacts, setContacts] = useState<Contact[]>([]);
  const [showAddModal, setShowAddModal] = useState(false);
  const [galleryMedia, setGalleryMedia] = useState<string[] | null>(null);
  const [newOffer, setNewOffer] = useState({ media: [] as string[], costPrice: '', phone: '', shopName: '', locationText: '', lat: undefined as number | undefined, lng: undefined as number | undefined });
  const [suggestions, setSuggestions] = useState<Contact[]>([]);
  const [isProcessing, setIsProcessing] = useState(false);
  const [isLocating, setIsLocating] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [copyFeedback, setCopyFeedback] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const addPhotoToOfferRef = useRef<HTMLInputElement>(null);
  const [targetOfferId, setTargetOfferId] = useState<string | null>(null);

  const loadData = async () => {
    if (!id) return;
    const allParts = await db.getAll<Part>('parts');
    const p = allParts.find(x => x.id === id);
    if (!p) return;
    setPart(p);
    const carData = await db.getById<Car>('cars', p.carId);
    setCar(carData || null);
    const allOffers = await db.getAll<Offer>('offers');
    setOffers(allOffers.filter(o => o.partId === id).sort((a,b) => b.createdAt - a.createdAt));
    setConfig(await db.getConfig());
    setContacts(await db.getAll<Contact>('contacts'));
  };

  useEffect(() => { loadData(); }, [id]);

  const handleShopNameChange = (val: string) => {
    const search = val.toUpperCase();
    setNewOffer(prev => ({ ...prev, shopName: search }));
    if (search.length > 1) setSuggestions(contacts.filter(c => c.name.toUpperCase().includes(search) || c.phone.includes(search)).slice(0, 5));
    else setSuggestions([]);
  };

  const handleLocate = () => {
    setIsLocating(true);
    navigator.geolocation.getCurrentPosition((pos) => {
      setNewOffer(prev => ({ ...prev, lat: pos.coords.latitude, lng: pos.coords.longitude, locationText: `\${pos.coords.latitude.toFixed(4)}, \${pos.coords.longitude.toFixed(4)}` }));
      setIsLocating(false);
    }, () => { alert('Включите GPS'); setIsLocating(false); }, { timeout: 10000 });
  };

  const handleSave = async () => {
    if (!newOffer.costPrice) return alert('Введите цену!');
    const offer: Offer = { id: crypto.randomUUID(), partId: id!, ...newOffer, shopName: newOffer.shopName.toUpperCase() || 'БЕЗ НАЗВАНИЯ', createdAt: Date.now() };
    localStorage.setItem('last_vendor', JSON.stringify({ shopName: offer.shopName, phone: offer.phone }));
    await db.saveOffer(offer, car!);
    setShowAddModal(false);
    setNewOffer({ media: [], costPrice: '', phone: '', shopName: '', locationText: '', lat: undefined, lng: undefined });
    loadData();
  };

  const processFiles = (files: FileList | null, isAdditional: boolean = false) => {
    if (!files) return;
    setIsProcessing(true);
    let count = 0; const results: string[] = [];
    Array.from(files).forEach(f => {
      const r = new FileReader();
      r.onloadend = async () => {
        results.push(r.result as string);
        if (++count === files.length) { 
          if (isAdditional && targetOfferId) {
            const offer = offers.find(o => o.id === targetOfferId);
            if (offer) await db.put('offers', { ...offer, media: [...offer.media, ...results] });
          } else setNewOffer(prev => ({ ...prev, media: [...prev.media, ...results] })); 
          setIsProcessing(false); setTargetOfferId(null); loadData();
        }
      };
      r.readAsDataURL(f);
    });
  };

  if (!part || !car || !config) return null;

  return (
    <div className="flex flex-col h-full bg-black relative">
      <header className="p-4 glass border-b border-white/10 pt-safe shrink-0 flex items-center justify-between z-20">
        <div className="flex items-center gap-4">
          <button onClick={() => navigate(`/car/\${car.id}`)} className="p-2.5 bg-neutral-900 rounded-xl text-neutral-400 border border-white/5"><ArrowLeft size={20} /></button>
          <div className="min-w-0"><h1 className="text-base font-black uppercase text-white truncate">{part.name}</h1><p className="text-[9px] text-amber-500 font-black uppercase tracking-widest mt-1">{car.make} {car.model}</p></div>
        </div>
        <button onClick={() => { if(car.vin) { navigator.clipboard.writeText(car.vin); setCopyFeedback(true); setTimeout(() => setCopyFeedback(false), 2000); } }} className={`flex items-center gap-2 px-3 py-2 rounded-xl transition-all \${copyFeedback ? 'bg-green-500 text-black' : 'bg-neutral-900 text-neutral-400 border border-white/5'}`}><div className="text-right"><p className="text-[7px] font-black uppercase opacity-60">VIN</p><p className="text-[10px] font-black tracking-widest uppercase">{car.vin || '—'}</p></div>{copyFeedback ? <Check size={14} /> : <Copy size={14} />}</button>
      </header>
      <div className="scroll-container no-scrollbar p-5 space-y-6 pb-40">
        {part.referenceMedia?.length > 0 && (
          <div className="space-y-3">
            <p className="text-[9px] font-black text-neutral-700 uppercase tracking-[0.3em] ml-2">ОБРАЗЕЦ</p>
            <div className="flex gap-3 overflow-x-auto no-scrollbar py-1">{part.referenceMedia.map((img, i) => (<div key={i} className="w-32 h-32 rounded-3xl overflow-hidden shrink-0 border border-white/10 shadow-2xl active-scale" onClick={() => setGalleryMedia([img])}><img src={img} className="w-full h-full object-cover" /></div>))}</div>
          </div>
        )}
        <div className="space-y-4">
          <p className="text-[9px] font-black text-neutral-700 uppercase tracking-[0.3em] ml-2">ВАРИАНТЫ ЦЕН ({offers.length})</p>
          {offers.map(offer => (
             <div key={offer.id} className="bg-neutral-900/60 border border-white/5 p-5 rounded-[2.5rem] space-y-4 shadow-xl">
                <div className="flex justify-between items-start">
                  <div className="min-w-0 pr-4"><p className="text-white text-3xl font-black tracking-tighter leading-none">{offer.costPrice} <span className="text-xs opacity-40">AED</span></p><div className="flex flex-col gap-0.5 mt-2"><p className="text-white text-base font-black tracking-tight">{offer.phone || '—'}</p><p className="text-amber-500 text-[9px] font-black tracking-widest uppercase opacity-70">{offer.shopName}</p></div></div>
                  <button onClick={() => deletingId === offer.id ? db.delete('offers', offer.id).then(loadData) : (setDeletingId(offer.id), setTimeout(() => setDeletingId(null), 3000))} className={`p-3 rounded-xl transition-all \${deletingId === offer.id ? 'bg-red-600 text-white' : 'bg-red-500/10 text-red-500'}`}>{deletingId === offer.id ? <span className="text-[8px] font-black uppercase">УДАЛИТЬ?</span> : <Trash2 size={18} />}</button>
                </div>
                <div className="flex gap-3 overflow-x-auto no-scrollbar">
                  {offer.media.map((img, i) => <div key={i} className="w-20 h-20 rounded-xl overflow-hidden shrink-0 active-scale" onClick={() => setGalleryMedia([img])}><img src={img} className="w-full h-full object-cover" /></div>)}
                  <button onClick={() => { setTargetOfferId(offer.id); addPhotoToOfferRef.current?.click(); }} className="w-20 h-20 rounded-xl border-2 border-dashed border-white/10 flex flex-col items-center justify-center text-neutral-700 bg-black active-scale shrink-0"><Plus size={20} /><span className="text-[7px] font-black uppercase mt-1">Фото</span></button>
                </div>
                <div className="flex gap-2 pt-4 border-t border-white/5">
                  <button onClick={() => window.location.href=`tel:\${offer.phone}`} className="flex-1 h-12 bg-neutral-800 rounded-xl flex items-center justify-center text-amber-500 active-scale"><Phone size={18} /></button>
                  <button onClick={() => window.open(`https://wa.me/\${offer.phone.replace(/\D/g, '')}`, '_blank')} className="flex-1 h-12 bg-neutral-800 rounded-xl flex items-center justify-center text-green-500 active-scale"><MessageSquare size={18} /></button>
                  {offer.lat && <button onClick={() => window.open(`https://www.google.com/maps?q=\${offer.lat},\${offer.lng}`, '_blank')} className="flex-1 h-12 bg-neutral-800 rounded-xl flex items-center justify-center text-blue-500 active-scale"><Navigation size={18} /></button>}
                </div>
             </div>
          ))}
        </div>
      </div>
      <div className="action-bar-fixed"><button onClick={() => setShowAddModal(true)} className="w-full h-18 bg-amber-500 text-black rounded-2xl flex items-center justify-center gap-2 font-black text-lg shadow-2xl active-scale border-4 border-black uppercase"><Plus size={24} strokeWidth={3} /> Добавить цену</button></div>
      {showAddModal && (
        <div className="fixed inset-0 z-[200] flex flex-col bg-black animate-modalUp">
          <header className="p-4 glass border-b border-white/10 pt-safe flex items-center justify-between">
            <button onClick={() => setShowAddModal(false)} className="p-2.5 bg-neutral-900 rounded-xl text-neutral-400 active-scale"><X size={20} /></button>
            <h2 className="text-[10px] font-black uppercase text-amber-500">НОВАЯ ЦЕНА</h2>
            <div className="w-10"/>
          </header>
          <div className="flex-1 overflow-y-auto p-6 space-y-8 pb-40 no-scrollbar">
            <section className="space-y-4"><label className="text-[10px] font-black text-neutral-600 uppercase tracking-widest ml-2 flex items-center gap-2"><Coins size={12}/> ЦЕНА (AED)</label><input type="number" inputMode="decimal" placeholder="0.00" className="w-full bg-neutral-900 border border-amber-500/30 rounded-3xl p-7 text-amber-500 text-5xl font-black outline-none text-center" value={newOffer.costPrice} onChange={e => setNewOffer({...newOffer, costPrice: e.target.value})} /></section>
            <section className="space-y-4 relative"><label className="text-[10px] font-black text-neutral-600 uppercase tracking-widest ml-2 flex items-center gap-2"><Store size={12}/> МАГАЗИН</label><input type="text" placeholder="ПОИСК..." className="w-full bg-neutral-900 border border-white/5 rounded-2xl p-5 text-white font-black outline-none uppercase" value={newOffer.shopName} onChange={e => handleShopNameChange(e.target.value)} />{suggestions.length > 0 && <div className="absolute top-full left-0 right-0 z-50 bg-neutral-900 border border-white/10 rounded-2xl mt-1 shadow-2xl overflow-hidden">{suggestions.map(c => <button key={c.phone} onClick={() => { setNewOffer({...newOffer, shopName: c.name, phone: c.phone}); setSuggestions([]); }} className="w-full p-4 flex items-center justify-between border-b border-white/5 active:bg-amber-500 active:text-black"><div><p className="text-[11px] font-black uppercase">{c.name}</p><p className="text-[9px] opacity-40">{c.phone}</p></div><Check size={14}/></button>)}</div>}</section>
            <section className="space-y-4"><label className="text-[10px] font-black text-neutral-600 uppercase tracking-widest ml-2 flex items-center gap-2"><Phone size={12}/> ТЕЛЕФОН</label><input type="tel" placeholder="+971..." className="w-full bg-neutral-900 border border-white/5 rounded-2xl p-5 text-white font-black outline-none" value={newOffer.phone} onChange={e => setNewOffer({...newOffer, phone: e.target.value})} /></section>
            <section className="space-y-4"><label className="text-[10px] font-black text-neutral-600 uppercase tracking-widest ml-2 flex items-center gap-2"><Camera size={12}/> ФОТО</label><div className="flex gap-4 overflow-x-auto no-scrollbar">{newOffer.media.map((img, i) => (<div key={i} className="w-24 h-24 rounded-2xl overflow-hidden shrink-0 relative"><img src={img} className="w-full h-full object-cover" /><button onClick={() => setNewOffer({...newOffer, media: newOffer.media.filter((_, idx) => idx !== i)})} className="absolute top-1 right-1 bg-black/60 p-1 rounded-lg text-white"><X size={14}/></button></div>))}<button onClick={() => fileInputRef.current?.click()} className="w-24 h-24 rounded-2xl border-2 border-dashed border-white/5 flex flex-col items-center justify-center text-neutral-700 bg-neutral-900 active-scale shrink-0 shadow-inner">{isProcessing ? <Loader2 className="animate-spin text-amber-500" /> : <Plus size={32} />}</button></div></section>
            <button onClick={handleLocate} className="w-full py-5 bg-neutral-900 rounded-2xl border border-white/5 flex items-center justify-center gap-3 active-scale text-neutral-400 uppercase font-black text-xs">{isLocating ? <Loader2 className="animate-spin"/> : <MapPin size={18}/>} {newOffer.locationText || "ОПРЕДЕЛИТЬ ЛОКАЦИЮ"}</button>
            <button onClick={handleSave} className="w-full py-6 bg-white text-black font-black text-xl rounded-3xl border-4 border-black uppercase shadow-2xl active-scale">СОХРАНИТЬ</button>
          </div>
        </div>
      )}
      <input ref={fileInputRef} type="file" accept="image/*" multiple className="hidden" onChange={(e) => processFiles(e.target.files)} />
      <input ref={addPhotoToOfferRef} type="file" accept="image/*" multiple className="hidden" onChange={(e) => processFiles(e.target.files, true)} />
      {galleryMedia && <div className="fixed inset-0 z-[1000] bg-black/98 flex flex-col animate-fadeIn backdrop-blur-3xl" onClick={() => setGalleryMedia(null)}><button className="absolute top-safe right-8 p-6 text-white active-scale"><X size={40}/></button><div className="flex-1 flex items-center justify-center p-6"><img src={galleryMedia[0]} className="max-w-full max-h-[85vh] object-contain rounded-[2.5rem] shadow-2xl" onClick={e => e.stopPropagation()} /></div></div>}
    </div>
  );
};
export default PartDetail;
EOF

cat <<'EOF' > screens/Contacts.tsx
import React, { useEffect, useState, useRef } from 'react';
import { db } from '../db';
import { Contact } from '../types';
import { Phone, MessageSquare, MapPin, Search, Users, Trash2, Navigation, Camera, X, Loader2, Calendar, Tag, Download, Upload } from 'lucide-react';

const ContactCard: React.FC<{ contact: Contact; onDelete: (phone: string) => void; onUpdate: () => void; onGalleryOpen: (photos: string[], index: number) => void; }> = ({ contact, onDelete, onUpdate, onGalleryOpen }) => {
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [isUploading, setIsUploading] = useState(false);
  const fileInputRef = useRef<HTMLInputElement>(null);
  useEffect(() => { if (confirmDelete) { const t = setTimeout(() => setConfirmDelete(false), 3000); return () => clearTimeout(t); } }, [confirmDelete]);

  const handlePhotoUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const files = Array.from(e.target.files || []); if (files.length === 0) return;
    setIsUploading(true); let processed = 0; const newPhotos: string[] = [];
    files.forEach(file => { const reader = new FileReader(); reader.onloadend = async () => { newPhotos.push(reader.result as string); if (++processed === files.length) { await db.put('contacts', { ...contact, media: [...(contact.media || []), ...newPhotos] }); setIsUploading(false); onUpdate(); } }; reader.readAsDataURL(file as File); });
  };

  return (
    <div className={`bg-neutral-900/60 border p-6 rounded-[2.5rem] flex flex-col gap-6 shadow-2xl relative animate-fadeIn transition-all \${confirmDelete ? 'border-red-500' : 'border-white/5'}`}>
      <div className="flex items-start justify-between">
        <div className="min-w-0 pr-4"><h3 className="text-2xl font-black text-white uppercase truncate tracking-tighter">{contact.name}</h3><div className="flex items-center gap-3"><span className="text-neutral-500 text-xs font-black">{contact.phone}</span><button onClick={() => confirmDelete ? onDelete(contact.phone) : setConfirmDelete(true)} className="text-neutral-800 p-1">{confirmDelete ? <span className="text-red-500 text-[10px] font-black uppercase">УДАЛИТЬ?</span> : <Trash2 size={16} />}</button></div></div>
        <div className="flex gap-2.5"><a href={`tel:\${contact.phone}`} className="w-14 h-14 bg-neutral-800 rounded-2xl flex items-center justify-center text-amber-500 shadow-xl border border-white/5"><Phone size={24} /></a><a href={`https://wa.me/\${contact.phone}`} target="_blank" className="w-14 h-14 bg-neutral-800 rounded-2xl flex items-center justify-center text-green-500 shadow-xl border border-white/5"><MessageSquare size={24} /></a></div>
      </div>
      <div className="space-y-3"><div className="flex items-center justify-between px-2"><p className="text-neutral-600 text-[9px] font-black uppercase tracking-widest">ГАЛЕРЕЯ / ВИЗИТКИ</p><button onClick={() => fileInputRef.current?.click()} className="text-amber-500">{isUploading ? <Loader2 size={18} className="animate-spin" /> : <Camera size={18} />}</button></div><div className="flex gap-3 overflow-x-auto no-scrollbar pb-1 min-h-[80px]">{contact.media?.map((img, i) => (<div key={i} onClick={() => onGalleryOpen(contact.media!, i)} className="w-20 h-20 rounded-xl overflow-hidden shrink-0 border border-white/10 relative shadow-lg active-scale"><img src={img} className="w-full h-full object-cover" /><button onClick={(e) => { e.stopPropagation(); db.put('contacts', { ...contact, media: contact.media!.filter((_, idx) => idx !== i) }).then(onUpdate); }} className="absolute top-1 right-1 p-1 bg-black/60 rounded-lg text-white shadow-lg"><X size={10} /></button></div>))}{!contact.media?.length && !isUploading && (<div onClick={() => fileInputRef.current?.click()} className="w-20 h-20 rounded-xl border-2 border-dashed border-white/5 flex items-center justify-center text-neutral-800 active-scale"><Camera size={24} /></div>)}</div><input ref={fileInputRef} type="file" accept="image/*" multiple className="hidden" onChange={handlePhotoUpload} /></div>
      <div className="space-y-6 bg-black/20 p-4 rounded-3xl border border-white/5">
        <div><p className="text-neutral-700 text-[9px] font-black uppercase tracking-[0.2em] mb-2.5 flex items-center gap-2"><Tag size={12} className="text-amber-500" /> МАРКИ</p><div className="flex flex-wrap gap-2">{contact.makes.slice(0, 10).map(m => (<span key={m} className="bg-amber-500/10 text-amber-500 text-[10px] font-black px-3 py-1.5 rounded-xl uppercase">{m}</span>))}</div></div>
        <div className="flex items-center gap-4 border-t border-white/5 pt-5"><div className="flex-1 min-w-0"><p className="text-neutral-600 text-[9px] font-black uppercase tracking-[0.2em] mb-1.5"><MapPin size={12} className="inline mr-1 text-amber-500" /> ЛОКАЦИЯ</p><p className="text-white text-xs font-bold uppercase truncate">{contact.lastLocationText || "НЕ УКАЗАНА"}</p></div>{contact.lastLat && <a href={`https://www.google.com/maps?q=\${contact.lastLat},\${contact.lastLng}`} target="_blank" className="p-4 bg-neutral-800 rounded-2xl text-amber-500 shadow-xl"><Navigation size={22} /></a>}</div>
      </div>
    </div>
  );
};

const Contacts: React.FC = () => {
  const [contacts, setContacts] = useState<Contact[]>([]);
  const [search, setSearch] = useState('');
  const [gallery, setGallery] = useState<{ photos: string[], index: number } | null>(null);
  const importInputRef = useRef<HTMLInputElement>(null);
  const loadData = async () => { const data = await db.getAll<Contact>('contacts'); setContacts(data.sort((a, b) => b.lastUsedAt - a.lastUsedAt)); };
  useEffect(() => { loadData(); }, []);

  const handleExport = async () => {
    const json = await db.exportDatabase(); const blob = new Blob([json], { type: 'application/json' }); const url = URL.createObjectURL(blob); const a = document.createElement('a'); a.href = url; a.download = `dubai_spares_backup.json`; a.click(); URL.revokeObjectURL(url);
  };

  const handleImport = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]; if (!file) return; const reader = new FileReader(); reader.onload = async (event) => { try { const json = event.target?.result as string; await db.importDatabase(json); alert('Готово!'); loadData(); } catch (err) { alert('Ошибка!'); } }; reader.readAsText(file);
  };

  const filtered = contacts.filter(c => c.name.toLowerCase().includes(search.toLowerCase()) || c.phone.includes(search) || c.makes.some(m => m.toLowerCase().includes(search.toLowerCase())));

  return (
    <div className="flex flex-col h-full bg-black">
      <header className="p-6 pt-safe shrink-0 glass border-b border-white/5 z-20 flex justify-between items-end">
        <div><h1 className="text-5xl font-black text-white tracking-tighter uppercase leading-none">База</h1><p className="text-neutral-600 font-black text-[10px] uppercase tracking-[0.3em] mt-3 ml-1 flex items-center gap-3"><div className="w-8 h-1 bg-amber-500 rounded-full" /> РЕЕСТР</p></div>
        <div className="flex gap-2"><button onClick={handleExport} className="w-12 h-12 bg-neutral-900 border border-white/5 rounded-xl flex items-center justify-center text-amber-500 shadow-lg"><Download size={20} /></button><button onClick={() => importInputRef.current?.click()} className="w-12 h-12 bg-neutral-900 border border-white/5 rounded-xl flex items-center justify-center text-green-500 shadow-lg"><Upload size={20} /></button><input ref={importInputRef} type="file" accept=".json" className="hidden" onChange={handleImport} /></div>
      </header>
      <div className="scroll-container no-scrollbar p-6 space-y-6">
        <div className="relative animate-fadeIn"><Search className="absolute left-6 top-1/2 -translate-y-1/2 text-neutral-700" size={24} /><input type="text" placeholder="ПОИСК..." className="w-full bg-neutral-950 border-2 border-neutral-900 rounded-3xl pl-16 pr-6 py-6 text-white focus:border-amber-500 outline-none font-black placeholder:text-neutral-800 uppercase shadow-inner text-base" value={search} onChange={e => setSearch(e.target.value)} /></div>
        <div className="flex flex-col gap-6">{filtered.map(c => <ContactCard key={c.phone} contact={c} onUpdate={loadData} onDelete={async (p) => { await db.delete('contacts', p); loadData(); }} onGalleryOpen={(photos, index) => setGallery({ photos, index })} />)}</div>
      </div>
      {gallery && <div className="fixed inset-0 z-[1000] bg-black/98 flex flex-col animate-fadeIn backdrop-blur-3xl" onClick={() => setGallery(null)}><button className="absolute top-safe right-8 p-6 text-white active-scale"><X size={40}/></button><div className="flex-1 flex items-center justify-center p-6"><img src={gallery.photos[gallery.index]} className="max-w-full max-h-[85vh] object-contain rounded-[2.5rem] shadow-2xl" onClick={e => e.stopPropagation()} /></div></div>}
    </div>
  );
};
export default Contacts;
EOF

cat <<'EOF' > screens/Statistics.tsx
import React, { useEffect, useState } from 'react';
import { db } from '../db';
import { Car } from '../types';
import { TrendingUp, DollarSign, PackageCheck, ArrowLeft } from 'lucide-react';
import { useNavigate } from 'react-router-dom';

const Statistics: React.FC = () => {
  const navigate = useNavigate();
  const [soldCars, setSoldCars] = useState<Car[]>([]);
  const [stats, setStats] = useState({ totalProfit: 0, count: 0 });

  useEffect(() => {
    const loadStats = async () => {
      const allCars = await db.getAll<Car>('cars');
      const sold = allCars.filter(c => c.status === 'completed');
      setStats({ totalProfit: sold.reduce((acc, car) => acc + (car.profit || 0), 0), count: sold.length });
      setSoldCars(sold.sort((a,b) => b.createdAt - a.createdAt));
    };
    loadStats();
  }, []);

  return (
    <div className="flex flex-col h-full bg-black">
      <header className="p-6 pt-safe shrink-0 glass border-b border-white/5 z-20 flex items-center gap-4"><button onClick={() => navigate('/')} className="p-2.5 bg-neutral-900 rounded-xl text-neutral-400 border border-white/5 shadow-inner"><ArrowLeft size={20} /></button><h1 className="text-2xl font-black text-white tracking-tighter uppercase mt-1">Статистика</h1></header>
      <div className="scroll-container no-scrollbar p-6 space-y-8 pb-40">
        <div className="bg-amber-500 p-6 rounded-[2.5rem] text-black shadow-2xl relative overflow-hidden"><div className="absolute top-0 right-0 p-4 opacity-10"><TrendingUp size={80} strokeWidth={3} /></div><p className="text-[10px] font-black uppercase tracking-widest mb-1 opacity-70">Общая прибыль (AED)</p><h2 className="text-5xl font-black tracking-tighter">{Math.ceil(stats.totalProfit).toLocaleString()}</h2><div className="mt-4 pt-4 border-t border-black/10"><p className="text-[8px] font-black uppercase opacity-60">Сделок</p><p className="text-lg font-black">{stats.count}</p></div></div>
        <section className="space-y-4"><label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2 flex items-center gap-2"><PackageCheck size={14} /> ИСТОРИЯ</label><div className="space-y-3">{soldCars.map(car => (<div key={car.id} onClick={() => navigate(`/car/\${car.id}`)} className="bg-neutral-900/40 border border-white/5 p-5 rounded-[2rem] flex items-center gap-4 active-scale shadow-lg"><div className="w-12 h-12 rounded-xl bg-green-500/10 flex items-center justify-center text-green-500"><DollarSign size={24} /></div><div className="flex-1 min-w-0"><h3 className="text-sm font-black text-white uppercase truncate">{car.make} {car.model}</h3><p className="text-[9px] text-neutral-500 font-bold uppercase">{new Date(car.createdAt).toLocaleDateString()}</p></div><div className="text-right"><p className="text-amber-500 font-black text-sm">+{Math.ceil(car.profit || 0)}</p><p className="text-[8px] text-neutral-700 font-black uppercase">AED</p></div></div>))}</div></section>
      </div>
    </div>
  );
};
export default Statistics;
EOF

cat <<'EOF' > screens/VendorSlider.tsx
import React, { useEffect, useState, useMemo } from 'react';
import { db } from '../db';
import { Car, Part, Offer } from '../types';
import { X, CameraOff, Eye, ChevronRight, CheckCircle2, Copy, Check } from 'lucide-react';
import { useNavigate, useSearchParams } from 'react-router-dom';

const VendorSlider: React.FC = () => {
  const navigate = useNavigate();
  const [searchParams] = useSearchParams();
  const filterMake = searchParams.get('make') || 'ALL';
  const [allData, setAllData] = useState<{ car: Car, parts: Part[] }[]>([]);
  const [loading, setLoading] = useState(true);
  const [gallery, setGallery] = useState<{ photos: string[], index: number } | null>(null);
  const [copyFeedback, setCopyFeedback] = useState<string | null>(null);

  useEffect(() => {
    const loadData = async () => {
      const allCars = await db.getAll<Car>('cars');
      const allParts = await db.getAll<Part>('parts');
      const allOffers = await db.getAll<Offer>('offers');
      const activeCars = allCars.filter(c => c.status === 'in_progress');
      const structured = activeCars.map(car => {
        const neededParts = allParts.filter(p => p.carId === car.id && !allOffers.some(o => o.partId === p.id));
        return { car, parts: neededParts };
      }).filter(item => item.parts.length > 0);
      setAllData(structured); setLoading(false);
    };
    loadData();
  }, []);

  const filteredData = useMemo(() => {
    if (filterMake === 'ALL') return allData;
    return allData.filter(d => d.car.make.toUpperCase() === filterMake.toUpperCase());
  }, [allData, filterMake]);

  if (loading) return null;

  return (
    <div className="h-full bg-black flex flex-col relative overflow-hidden select-none touch-none">
      <div className="absolute top-safe right-4 z-[250] pt-2"><button onClick={() => navigate('/')} className="w-12 h-12 bg-black/40 backdrop-blur-md border border-white/10 rounded-full flex items-center justify-center text-white active-scale"><X size={28}/></button></div>
      <div className="snap-container no-scrollbar flex-1 h-full touch-pan-x">
        {filteredData.map(({ car, parts }, idx) => (
          <div key={car.id} className="snap-slide h-full flex flex-col bg-black overflow-hidden border-r border-white/5">
            <div className="w-full h-[35vh] relative shrink-0 bg-neutral-900" onClick={() => car.media?.[0] && setGallery({ photos: car.media, index: 0 })}>
              {car.media?.[0] ? <img src={car.media[0]} className="w-full h-full object-cover" /> : <div className="w-full h-full flex items-center justify-center text-neutral-800"><CameraOff size={40}/></div>}
              <div className="absolute inset-0 bg-gradient-to-t from-black via-transparent to-black/30" />
              <div className="absolute bottom-6 left-8 flex items-center gap-4"><span className="bg-amber-500 text-black px-2.5 py-1 rounded-lg font-black text-[12px] uppercase shadow-2xl border-2 border-black">{idx + 1}/{filteredData.length}</span><div className="flex flex-col"><span className="text-white font-black text-2xl uppercase tracking-tighter leading-none">{car.make} {car.model}</span><span className="text-amber-500 font-black text-[10px] uppercase tracking-[0.2em] mt-1.5">{car.year}</span></div></div>
            </div>
            <div className="px-8 mt-6">
               <button onClick={() => { if(car.vin) { navigator.clipboard.writeText(car.vin); setCopyFeedback(car.vin); setTimeout(() => setCopyFeedback(null), 2000); } }} className={`w-full p-6 rounded-[2rem] border-4 flex items-center justify-between transition-all active-scale \${copyFeedback === car.vin ? 'bg-green-500 border-black text-black' : 'bg-neutral-900 border-white/10 text-white shadow-xl'}`}><div className="text-left"><p className={`text-[10px] font-black uppercase tracking-[0.3em] mb-1.5 \${copyFeedback === car.vin ? 'text-black/60' : 'text-neutral-500'}`}>VIN CODE (TAP TO COPY)</p><p className="text-2xl font-black tracking-[0.15em] leading-none uppercase">{car.vin || 'НЕ УКАЗАН'}</p></div>{copyFeedback === car.vin ? <Check size={28} strokeWidth={3} /> : <Copy size={28} className="text-amber-500" strokeWidth={3} />}</button>
            </div>
            <div className="flex-1 overflow-y-auto no-scrollbar px-8 space-y-3 pb-12 pt-6 touch-pan-y">
              <p className="text-[10px] font-black text-neutral-600 uppercase tracking-[0.3em] mb-4">ДЕТАЛИ ({parts.length})</p>
              {parts.map((p, pIdx) => (
                <div key={p.id} onClick={() => navigate(`/part/\${p.id}`)} className="px-6 py-5 rounded-3xl bg-neutral-900/60 border border-white/5 flex items-center justify-between active-scale transition-all shadow-xl"><div className="min-w-0 flex items-center gap-5"><span className="w-8 h-8 rounded-full bg-white/5 flex items-center justify-center font-black text-xs text-neutral-500 shrink-0 border border-white/10">{pIdx + 1}</span><h4 className="text-base font-black text-white uppercase leading-none truncate tracking-tight">{p.name}</h4></div><div className="flex items-center gap-4">{p.referenceMedia?.[0] && <Eye size={20} className="text-amber-500/40"/>}<ChevronRight size={20} className="text-neutral-800" /></div></div>
              ))}
            </div>
          </div>
        ))}
        {filteredData.length === 0 && <div className="w-full h-full flex flex-col items-center justify-center p-12 text-center opacity-20"><CheckCircle2 size={100} className="mb-8 text-green-500" /><p className="font-black uppercase tracking-[0.3em] text-sm">Нет заказов</p></div>}
      </div>
      {gallery && <div className="fixed inset-0 z-[500] bg-black/98 flex flex-col animate-fadeIn backdrop-blur-3xl" onClick={() => setGallery(null)}><div className="flex-1 flex items-center justify-center p-6"><img src={gallery.photos[gallery.index]} className="max-w-full max-h-[85vh] object-contain rounded-[2.5rem] shadow-2xl border border-white/10" onClick={e => e.stopPropagation()} /></div></div>}
    </div>
  );
};
export default VendorSlider;
EOF

cat <<'EOF' > screens/EstimateView.tsx
import React, { useEffect, useState, useMemo } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { db } from '../db';
import { Car, Part, Offer, AppConfig } from '../types';
import { ArrowLeft, Box, Check, Star, Settings2, X, Coins, Percent } from 'lucide-react';

const EstimateView: React.FC = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  const [car, setCar] = useState<Car | null>(null);
  const [parts, setParts] = useState<(Part & { offers: Offer[] })[]>([]);
  const [config, setConfig] = useState<AppConfig | null>(null);
  const [showSettingsModal, setShowSettingsModal] = useState(false);
  const [localRate, setLocalRate] = useState<string>('');
  const [localMarkup, setLocalMarkup] = useState<string>('');

  const loadData = async () => {
    if (!id) return;
    const carData = await db.getById<Car>('cars', id);
    if (!carData) return;
    setCar(carData);
    const allParts = await db.getAll<Part>('parts');
    const allOffers = await db.getAll<Offer>('offers');
    setParts(allParts.filter(p => p.carId === id).map(p => ({ ...p, offers: allOffers.filter(o => o.partId === p.id) })));
    const appConfig = await db.getConfig();
    setConfig(appConfig); setLocalRate(appConfig.targetRate.toString()); setLocalMarkup(appConfig.defaultMarkup.toString());
  };

  useEffect(() => { loadData(); }, [id]);

  const items = useMemo(() => {
    if (!config) return [];
    return parts.filter(p => p.offers.length > 0).map(p => {
      const offer = p.offers[0];
      const priceAED = Math.ceil((parseFloat(offer.costPrice) || 0) * (1 + (config.defaultMarkup / 100)));
      return { name: p.name, priceAED, thumb: offer.media?.[0], shop: offer.shopName !== 'ПОСТАВЩИК' ? offer.shopName : '' };
    });
  }, [parts, config]);

  const totalSumAED = useMemo(() => items.reduce((acc, i) => acc + i.priceAED, 0), [items]);
  const totalConverted = useMemo(() => config ? Math.ceil(totalSumAED * config.targetRate) : 0, [totalSumAED, config]);

  const updateConfig = async (key: string, value: any) => {
    if (!config) return;
    const newConfig = { ...config, [key]: value };
    setConfig(newConfig); await db.put('config', newConfig);
  };

  if (!car || !config) return null;

  return (
    <div className="flex flex-col h-full bg-black text-white overflow-hidden select-none">
      <div className="p-4 pt-safe flex items-center justify-between no-print shrink-0 bg-black/80 backdrop-blur-md z-[100] border-b border-white/5">
        <button onClick={() => navigate(`/car/\${car.id}`)} className="p-2.5 bg-neutral-900 rounded-xl text-neutral-400 active-scale border border-white/5"><ArrowLeft size={18} /></button>
        <button onClick={() => setShowSettingsModal(true)} className="bg-amber-500 text-black px-4 py-2.5 rounded-xl font-black text-[10px] uppercase flex items-center gap-2 active-scale shadow-lg border-2 border-black"><Settings2 size={14} /> Настройка</button>
        <div className="w-10"/>
      </div>
      <div className="flex-1 flex flex-col p-3 overflow-y-auto no-scrollbar">
        <div className="flex justify-between items-center mb-3 opacity-60"><h2 className="text-[10px] font-black uppercase tracking-[0.5em] text-amber-500">DUBAI SPARES CIS</h2><div className="flex items-center gap-1.5"><Star size={8} fill="#f59e0b" className="text-amber-500" /><span className="text-[8px] font-black uppercase text-white">ESTIMATE 2025</span></div></div>
        <div className="w-full h-44 rounded-[2rem] overflow-hidden border border-white/10 shadow-2xl mb-4 bg-neutral-900 shrink-0">{car.media?.[0] ? (<img src={car.media[0]} className="w-full h-full object-cover" />) : (<div className="w-full h-full flex items-center justify-center text-neutral-800"><Box size={32}/></div>)}</div>
        <div className="mb-5 px-1"><div className="flex items-center gap-2 mb-0.5"><span className="bg-amber-500 text-black px-1.5 py-0.5 rounded-md font-black text-[9px] uppercase leading-none shadow-sm">{car.year}</span><h1 className="text-2xl font-black uppercase tracking-tighter leading-none truncate">{car.make} {car.model}</h1></div>{car.vin && <p className="text-white/20 text-[8px] font-black uppercase tracking-[0.2em] ml-0.5">{car.vin}</p>}</div>
        <div className="flex-1 space-y-1 mb-6">{items.map((item, i) => (<div key={i} className="bg-neutral-900/60 border border-white/5 p-1.5 rounded-xl flex items-center gap-3"><div className="w-10 h-10 bg-neutral-950 rounded-lg overflow-hidden shrink-0 border border-white/10 shadow-inner">{item.thumb ? <img src={item.thumb} className="w-full h-full object-cover" /> : <div className="w-full h-full flex items-center justify-center text-neutral-800"><Box size={12}/></div>}</div><div className="flex-1 min-w-0"><h3 className="text-[10px] font-black uppercase text-white/90 leading-tight truncate tracking-tight">{item.name}</h3><div className="flex items-center gap-1.5"><Check size={8} className="text-green-500" strokeWidth={4} /><span className="text-[7px] font-bold text-neutral-600 uppercase tracking-widest">{item.shop || 'В НАЛИЧИИ'}</span></div></div><div className="text-right pr-1"><p className="text-base font-black text-amber-500 tracking-tighter leading-none">{item.priceAED.toLocaleString()}</p><p className="text-[6px] font-black text-neutral-700 uppercase mt-0.5">AED</p></div></div>))}</div>
        <div className="bg-white text-black p-5 rounded-[2.5rem] shadow-2xl border-4 border-black shrink-0"><div className="flex justify-between items-end mb-3"><div><p className="text-[8px] font-black uppercase tracking-widest mb-0.5 opacity-40">ИТОГО К ОПЛАТЕ</p><h2 className="text-4xl font-black tracking-tighter leading-none">{totalSumAED.toLocaleString()}</h2></div><span className="text-[10px] font-black opacity-30 uppercase mb-0.5">AED (ДУБАЙ)</span></div><div className="pt-3 border-t border-black/5 flex justify-between items-end"><div><p className="text-[7px] font-black uppercase tracking-widest mb-0.5 opacity-40">ЭКВИВАЛЕНТ ({config.targetCurrency})</p><h3 className="text-xl font-black tracking-tighter leading-none">~ {totalConverted.toLocaleString()}</h3></div><div className="text-right"><p className="text-[6px] font-black opacity-30 uppercase leading-none">КУРС: 1 AED = {config.targetRate}</p><p className="text-[6px] font-black opacity-30 uppercase leading-none mt-0.5">НАЦЕНКА: {config.defaultMarkup}%</p></div></div></div>
        <div className="mt-4 px-2 opacity-20 text-[7px] font-bold uppercase tracking-widest leading-relaxed text-center">{config.termsAndConditions.replace(/\n/g, ' • ')}</div>
      </div>
      {showSettingsModal && (
        <div className="fixed inset-0 z-[200] flex items-end justify-center bg-black/90 animate-fadeIn" onClick={() => setShowSettingsModal(false)}>
          <div className="w-full max-w-[448px] bg-neutral-900 border-t border-white/10 rounded-t-[3rem] p-8 pb-12 space-y-8 animate-modalUp" onClick={e => e.stopPropagation()}>
            <div className="flex justify-between items-center"><h2 className="text-2xl font-black uppercase tracking-tighter flex items-center gap-3"><Settings2 className="text-amber-500" /> Параметры</h2><button onClick={() => setShowSettingsModal(false)} className="p-2 bg-white/5 rounded-xl"><X /></button></div>
            <div className="space-y-4"><p className="text-[10px] font-black text-neutral-500 uppercase tracking-widest ml-2">Валюта</p><div className="grid grid-cols-3 gap-2">{['USD', 'RUB', 'KZT', 'TJS', 'AED'].map(cur => (<button key={cur} onClick={() => updateConfig('targetCurrency', cur)} className={`py-3.5 rounded-2xl font-black text-xs transition-all active-scale border \${config.targetCurrency === cur ? 'bg-amber-500 text-black border-amber-500 shadow-lg' : 'bg-black text-neutral-600 border-white/5'}`}>{cur}</button>))}</div></div>
            <div className="grid grid-cols-2 gap-4">
              <div className="space-y-4"><label className="text-[10px] font-black text-neutral-500 uppercase tracking-widest ml-2 flex items-center gap-2"><Coins size={12}/> Курс</label><input type="text" inputMode="decimal" className="w-full bg-black border border-white/10 rounded-2xl p-5 text-white text-xl font-black outline-none focus:border-amber-500 text-center shadow-inner" value={localRate} onChange={e => { const val = e.target.value.replace(',', '.').replace(/[^\d.]/g, ''); setLocalRate(val); if(val !== '' && !val.endsWith('.')) updateConfig('targetRate', parseFloat(val)); }} /></div>
              <div className="space-y-4"><label className="text-[10px] font-black text-neutral-500 uppercase tracking-widest ml-2 flex items-center gap-2"><Percent size={12}/> Наценка %</label><input type="number" inputMode="numeric" className="w-full bg-black border border-white/10 rounded-2xl p-5 text-white text-xl font-black outline-none focus:border-amber-500 text-center shadow-inner" value={localMarkup} onChange={e => { const val = e.target.value.replace(/[^\d]/g, ''); setLocalMarkup(val); if(val !== '') updateConfig('defaultMarkup', parseInt(val)); }} /></div>
            </div>
            <button onClick={() => setShowSettingsModal(false)} className="w-full py-6 bg-white text-black font-black text-xl rounded-3xl border-4 border-black uppercase active-scale shadow-2xl">ПРИМЕНИТЬ</button>
          </div>
        </div>
      )}
    </div>
  );
};
export default EstimateView;
EOF

cat <<'EOF' > screens/Settings.tsx
import React, { useEffect, useState } from 'react';
import { db } from '../db';
import { AppConfig } from '../types';
import { Save, Phone, Percent, ArrowLeft, RotateCcw, Loader2, FileText, Globe } from 'lucide-react';
import { useNavigate } from 'react-router-dom';

const Settings: React.FC = () => {
  const navigate = useNavigate();
  const [config, setConfig] = useState<AppConfig | null>(null);
  const [isSaving, setIsSaving] = useState(false);
  useEffect(() => { db.getConfig().then(setConfig); }, []);

  const handleSave = async () => {
    if (!config) return;
    setIsSaving(true);
    await db.put('config', config);
    setTimeout(() => { setIsSaving(false); alert('Настройки сохранены'); }, 500);
  };

  if (!config) return null;

  return (
    <div className="flex flex-col h-full bg-black">
      <header className="p-6 pt-safe shrink-0 glass border-b border-white/5 z-20 flex items-center gap-4"><button onClick={() => navigate('/')} className="p-2.5 bg-neutral-900 rounded-xl text-neutral-400 active-scale border border-white/5"><ArrowLeft size={20} /></button><h1 className="text-2xl font-black text-white tracking-tighter uppercase leading-none mt-1">Опции</h1></header>
      <div className="scroll-container no-scrollbar p-6 space-y-10">
        <section className="space-y-4"><label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2 flex items-center gap-2"><Phone size={12}/> WHATSAPP МЕНЕДЖЕРА</label><input type="text" placeholder="971500000000" className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase focus:border-amber-500 text-[16px] shadow-inner" value={config.whatsappNumber} onChange={e => setConfig({ ...config, whatsappNumber: e.target.value.replace(/\D/g, '') })} /></section>
        <section className="space-y-4"><label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2 flex items-center gap-2"><Percent size={12}/> НАЦЕНКА (%)</label><input type="number" className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase focus:border-amber-500 text-[16px] shadow-inner" value={config.defaultMarkup} onChange={e => setConfig({ ...config, defaultMarkup: parseInt(e.target.value) || 0 })} /></section>
        <section className="space-y-4"><label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2 flex items-center gap-2"><Globe size={12}/> ВАЛЮТА</label><input type="text" className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white font-bold uppercase focus:border-amber-500 text-[16px] shadow-inner" value={config.targetCurrency} onChange={e => setConfig({ ...config, targetCurrency: e.target.value.toUpperCase() })} /></section>
        <section className="space-y-4"><label className="text-neutral-600 text-[10px] font-black uppercase tracking-widest ml-2 flex items-center gap-2"><FileText size={12}/> УСЛОВИЯ</label><textarea className="w-full bg-neutral-900 border border-white/5 rounded-2xl px-5 py-4 text-white h-32 text-sm pt-4 resize-none" value={config.termsAndConditions} onChange={e => setConfig({ ...config, termsAndConditions: e.target.value })} /></textarea></section>
        <section className="pt-10 border-t border-white/5"><button onClick={() => confirm('Сбросить всё?') && indexedDB.deleteDatabase('DubaiSparesDB') && window.location.reload()} className="w-full py-6 text-red-500 font-black text-[10px] uppercase border border-red-500/20 rounded-2xl flex items-center justify-center gap-2 active-scale"><RotateCcw size={14}/> ПОЛНЫЙ СБРОС</button></section>
      </div>
      <div className="action-bar-fixed"><button onClick={handleSave} disabled={isSaving} className="w-full h-18 bg-white text-black rounded-3xl flex items-center justify-center gap-2 font-black text-lg shadow-2xl active-scale border-4 border-black uppercase transition-all disabled:opacity-50">{isSaving ? <Loader2 className="animate-spin" size={24}/> : <><Save size={24} /> СОХРАНИТЬ ВСЁ</>}</button></div>
    </div>
  );
};
export default Settings;
EOF

# 5. Metadata & Progressive Web App
cat <<'EOF' > metadata.json
{
  "name": "DUBAI SPARES CIS",
  "description": "Мобильное приложение для закупщика автозапчастей в ОАЭ. Оффлайн-режим, упор на фото и скорость работы.",
  "requestFramePermissions": [
    "camera",
    "geolocation"
  ]
}
EOF

cat <<'EOF' > manifest.webmanifest
{
  "name": "DUBAI SPARES CIS",
  "short_name": "DubaiSpares",
  "description": "Mobile app for spare parts procurement in UAE.",
  "start_url": "index.html",
  "display": "standalone",
  "background_color": "#000000",
  "theme_color": "#000000",
  "orientation": "portrait",
  "icons": [
    {
      "src": "https://cdn-icons-png.flaticon.com/512/3202/3202926.png",
      "sizes": "512x512",
      "type": "image/png",
      "purpose": "any maskable"
    }
  ]
}
EOF

cat <<'EOF' > sw.js
const CACHE_NAME = 'spares-v1.4';
const ASSETS = [
  'index.html',
  'manifest.webmanifest',
  'https://cdn.tailwindcss.com',
  'https://esm.sh/react@^19.2.4',
  'https://esm.sh/react-dom@^19.2.4/',
  'https://esm.sh/react-router-dom@^7.13.0',
  'https://esm.sh/lucide-react@^0.563.0'
];

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(ASSETS)));
});

self.addEventListener('fetch', (event) => {
  event.respondWith(caches.match(event.request).then((response) => response || fetch(event.request)));
});
EOF

echo "Done! Reconstructed exactly 21 files."
echo "Project Tree:"
find . -maxdepth 2 -not -path '*/.*'

echo ""
echo "Next Commands:"
echo "1. npm install"
echo "2. npm run build"
echo "3. (Optional) git add . && git commit -m 're-init' && git push"