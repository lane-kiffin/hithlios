import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// https://vite.dev/config/
export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    host: true, // Allow network access
  },
  build: {
    target: 'esnext',
    sourcemap: true,
    rollupOptions: {
      onwarn(warning, warn) {
        // Suppress warnings about optional peer deps
        if (warning.message?.includes('Use of eval')) return;
        if (warning.message?.includes('annotation that Rollup cannot interpret')) return;
        warn(warning);
      },
    },
  },
  resolve: {
    alias: {
      // Fix for some wallet libraries
      process: 'process/browser',
    },
  },
  define: {
    // Fix for some wallet libraries that expect Node globals
    'process.env': {},
    global: 'globalThis',
  },
  optimizeDeps: {
    include: [
      'framer-motion',
      'zustand',
      'styled-components',
    ],
  },
})
