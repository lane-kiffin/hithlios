// Main App component with Privy authentication

import { useEffect } from 'react';
import { PrivyProvider, usePrivy } from '@privy-io/react-auth';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { GlobalStyles } from './styles/GlobalStyles';
import { LoginPage } from './components/Login';
import { GameView } from './components/GameView';
import { backendAPI } from './api/backend';
import { PRIVY_APP_ID } from './api/config';

// Create React Query client
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 1000 * 60,
      retry: 1,
    },
  },
});

// Main app content with auth check
function AppContent() {
  const { ready, authenticated, getAccessToken } = usePrivy();

  // Set up token provider for backend API
  useEffect(() => {
    backendAPI.setTokenProvider(async () => {
      try {
        const token = await getAccessToken();
        return token;
      } catch {
        return null;
      }
    });
  }, [getAccessToken]);

  // TEMPORARY: Skip auth to preview the full app UI
  const SKIP_AUTH_FOR_PREVIEW = true;
  
  if (SKIP_AUTH_FOR_PREVIEW) {
    return <GameView />;
  }

  // Show loading while Privy initializes
  if (!ready) {
    return <SplashScreen />;
  }

  // Show login or game based on auth state
  return authenticated ? <GameView /> : <LoginPage />;
}

// Splash screen during initialization - using actual iOS assets
function SplashScreen() {
  return (
    <div style={{
      display: 'flex',
      flexDirection: 'column',
      alignItems: 'center',
      justifyContent: 'center',
      height: '100vh',
      background: '#000',
      color: '#fff',
    }}>
      <img 
        src="/assets/logo-splash.png" 
        alt="Hit One" 
        style={{ 
          height: '80px', 
          width: 'auto',
          marginBottom: '30px',
        }} 
      />
      <div style={{
        width: '40px',
        height: '40px',
        border: '3px solid rgba(255,255,255,0.2)',
        borderTopColor: '#fff',
        borderRadius: '50%',
        animation: 'spin 1s linear infinite',
      }} />
      <style>{`
        @keyframes spin {
          to { transform: rotate(360deg); }
        }
      `}</style>
    </div>
  );
}

// Root App with providers
export default function App() {
  // Check if Privy App ID is configured
  if (!PRIVY_APP_ID) {
    return (
      <div style={{
        display: 'flex',
        flexDirection: 'column',
        alignItems: 'center',
        justifyContent: 'center',
        height: '100vh',
        background: '#000',
        color: '#fff',
        padding: '40px',
        textAlign: 'center',
      }}>
        <h1 style={{ marginBottom: '20px' }}>⚠️ Configuration Required</h1>
        <p style={{ color: '#888', maxWidth: '500px' }}>
          Please set <code style={{ background: '#222', padding: '4px 8px', borderRadius: '4px' }}>VITE_PRIVY_APP_ID</code> in your <code>.env</code> file.
        </p>
        <pre style={{
          background: '#111',
          padding: '20px',
          borderRadius: '8px',
          marginTop: '20px',
          textAlign: 'left',
        }}>
{`# .env
VITE_PRIVY_APP_ID=your-privy-app-id
VITE_API_URL=http://localhost:3001
VITE_WS_URL=ws://localhost:3001`}
        </pre>
      </div>
    );
  }

  return (
    <PrivyProvider
      appId={PRIVY_APP_ID}
      config={{
        appearance: {
          theme: 'dark',
          accentColor: '#33f280',
          // Avoid passing "" (renders an <img src=""> in some contexts and triggers console errors)
          logo: '/assets/logo-white.png',
        },
        loginMethods: ['twitter', 'email', 'wallet'],
        embeddedWallets: {
          ethereum: {
            createOnLogin: 'users-without-wallets',
          },
        },
      }}
    >
      <QueryClientProvider client={queryClient}>
        <GlobalStyles />
        <AppContent />
      </QueryClientProvider>
    </PrivyProvider>
  );
}
