# Hit One - Web App

React web version of the Hit One trading slot machine app, matching the Swift iOS app's design and functionality.

## Setup

1. **Install dependencies:**
   ```bash
   cd web
   npm install
   ```

2. **Configure environment:**
   Create a `.env` file in the `web` directory:
   ```env
   # Privy App ID (required) - get from https://dashboard.privy.io
   VITE_PRIVY_APP_ID=your-privy-app-id
   
   # Backend API URL
   VITE_API_URL=http://localhost:3001
   
   # WebSocket URL for real-time prices
   VITE_WS_URL=ws://localhost:3001
   ```

3. **Start development server:**
   ```bash
   npm run dev
   ```

4. **Open in browser:**
   Navigate to `http://localhost:5173`

## Tech Stack

- **React 18** + TypeScript
- **Vite** - Build tool
- **Framer Motion** - Animations (matches SwiftUI springs)
- **Zustand** - State management (matches ObservableObject pattern)
- **Styled Components** - CSS-in-JS styling
- **@privy-io/react-auth** - Authentication (same as iOS app)
- **@tanstack/react-query** - Data fetching

## Project Structure

```
web/
├── src/
│   ├── api/              # API client & config
│   ├── components/
│   │   ├── BetControls/  # Bet slider & presets
│   │   ├── Chart/        # Live trading chart
│   │   ├── Common/       # Reusable UI components
│   │   ├── GameView/     # Main game screen
│   │   ├── Login/        # Login page
│   │   ├── Sidebar/      # Navigation sidebar
│   │   └── SlotMachine/  # Slot reels
│   ├── hooks/            # Custom hooks (WebSocket, etc.)
│   ├── stores/           # Zustand stores
│   ├── styles/           # Theme & global styles
│   ├── types/            # TypeScript definitions
│   ├── App.tsx           # Root component
│   └── main.tsx          # Entry point
└── index.html
```

## Features Matching iOS

- ✅ Slot machine with spinning animations
- ✅ Sequential lock animations (Asset → Leverage → Side)
- ✅ Live trading chart with PNL tracking
- ✅ Real-time price updates via WebSocket
- ✅ Glassmorphism UI design
- ✅ Spring physics animations
- ✅ Double down / Sell half controls
- ✅ Position close with reveal animation
- ✅ Privy authentication (Twitter/X, email)
- ✅ Responsive design (mobile & desktop)

## iOS-Specific Features Not Included

- ❌ Live Activities (lock screen widgets)
- ❌ Native haptic feedback
- ❌ Screenshot detection to close
- ❌ Metal shaders (replaced with CSS)
- ❌ APNS push notifications

## Development

```bash
# Start dev server
npm run dev

# Build for production
npm run build

# Preview production build
npm run preview

# Type check
npm run typecheck
```

## Deployment

Build the app and deploy the `dist` folder to any static hosting:

```bash
npm run build
```

Recommended platforms:
- Vercel
- Netlify
- Cloudflare Pages
