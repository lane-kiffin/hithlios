# Hit Trading App - React Vite PWA Build Guide

> A comprehensive guide to recreating the native iOS Swift app as a Progressive Web App with React, maintaining the premium "liquid glass" aesthetic and slot machine trading experience.

## Table of Contents

1. [Project Setup](#1-project-setup)
2. [Design System](#2-design-system)
3. [Background & Gradients](#3-backgrounds--premium-gradients)
4. [Glass Container Styles](#4-glass-container-styles)
5. [Core Components](#5-core-components)
6. [Animations](#6-animations)
7. [State Management](#7-state-management)
8. [PWA Considerations](#8-pwa-considerations)
9. [Live Activity Alternatives](#9-live-activity-alternatives)

---

## 1. Project Setup

### Initialize Project

```bash
npm create vite@latest hit-pwa -- --template react-ts
cd hit-pwa
npm install
```

### Required Dependencies

```bash
# Styling & Animation
npm install framer-motion tailwindcss postcss autoprefixer
npm install @tailwindcss/forms

# State Management
npm install zustand

# PWA Support
npm install vite-plugin-pwa workbox-window

# Real-time WebSocket (for Binance price feeds)
npm install reconnecting-websocket

# Charts (optional, for custom chart)
npm install lightweight-charts
# Or build custom canvas/SVG chart

# Auth (Privy)
npm install @privy-io/react-auth

# Supabase
npm install @supabase/supabase-js

# Haptics (web alternative)
# Use Web Vibration API (navigator.vibrate)

# Utility
npm install clsx
```

### PWA Configuration (`vite.config.ts`)

```typescript
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import { VitePWA } from 'vite-plugin-pwa'

export default defineConfig({
  plugins: [
    react(),
    VitePWA({
      registerType: 'autoUpdate',
      includeAssets: ['favicon.ico', 'apple-touch-icon.png', 'masked-icon.svg'],
      manifest: {
        name: 'Hit - Mystery Trading',
        short_name: 'Hit',
        description: 'Spin to trade with mystery leverage',
        theme_color: '#000000',
        background_color: '#000000',
        display: 'standalone',
        orientation: 'portrait',
        icons: [
          { src: '/icon-192.png', sizes: '192x192', type: 'image/png' },
          { src: '/icon-512.png', sizes: '512x512', type: 'image/png' },
          { src: '/icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' }
        ]
      }
    })
  ]
})
```

### Tailwind Configuration (`tailwind.config.js`)

```javascript
/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: {
    extend: {
      colors: {
        // App accent colors
        'profit': 'rgb(51, 242, 128)',      // #33F280 - bright green
        'loss': 'rgb(255, 89, 89)',          // #FF5959 - bright red
        'profit-muted': 'rgb(51, 242, 128, 0.5)',
        'loss-muted': 'rgb(255, 89, 89, 0.5)',
        
        // Slot accent colors
        'slot-asset': 'rgb(255, 115, 102)',    // coral/red
        'slot-leverage': 'rgb(255, 191, 77)',  // gold/yellow
        'slot-side': 'rgb(102, 217, 255)',     // cyan/blue
      },
      fontFamily: {
        'rounded': ['SF Pro Rounded', 'Inter', 'system-ui', 'sans-serif'],
        'mono': ['SF Mono', 'Menlo', 'monospace'],
      },
      boxShadow: {
        'glass': '0 1px 2px rgba(0,0,0,0.15), 0 8px 16px rgba(0,0,0,0.35)',
        'glass-elevated': '0 1px 2px rgba(0,0,0,0.15), 0 16px 24px rgba(0,0,0,0.45)',
        'glow-green': '0 4px 20px rgba(51, 242, 128, 0.4)',
        'glow-red': '0 4px 20px rgba(255, 89, 89, 0.4)',
      },
      backdropBlur: {
        'glass': '20px',
      },
      animation: {
        'pulse-slow': 'pulse 3s cubic-bezier(0.4, 0, 0.6, 1) infinite',
        'glow-pulse': 'glow-pulse 2s ease-in-out infinite alternate',
        'shimmer': 'shimmer 0.6s linear infinite',
        'spin-slot': 'spin-slot 0.08s linear infinite',
      },
      keyframes: {
        'glow-pulse': {
          '0%': { opacity: '0.5' },
          '100%': { opacity: '1' },
        },
        'shimmer': {
          '0%': { transform: 'translateX(-100%)' },
          '100%': { transform: 'translateX(100%)' },
        },
        'spin-slot': {
          '0%': { transform: 'translateY(0)' },
          '100%': { transform: 'translateY(-24px)' },
        },
      },
    },
  },
  plugins: [],
}
```

---

## 2. Design System

### Typography

The app uses **SF Pro Rounded** (system font on iOS). For web, use **Inter** with `font-variation-settings` or consider:

```css
/* Global CSS */
@import url('https://rsms.me/inter/inter.css');

:root {
  --font-rounded: 'Inter', system-ui, -apple-system, sans-serif;
  --font-mono: 'SF Mono', 'Fira Code', monospace;
}
```

**Font Weights Used:**
- **Black (900)**: Headlines, PNL amounts, slot values
- **Bold (700)**: Buttons, labels, important text
- **Semibold (600)**: Secondary text, icons
- **Medium (500)**: Body text, descriptions

**Letter Spacing:**
- Labels/Status: `tracking-wider` (1-1.5px)
- Large numbers: `tracking-tight` (-0.5px)

### Color Palette

```typescript
// src/lib/colors.ts
export const colors = {
  // Backgrounds
  background: '#000000',
  surface: 'rgba(0, 0, 0, 0.45)',
  surfaceElevated: 'rgba(0, 0, 0, 0.5)',
  
  // Glass effects
  glassFill: 'rgba(0, 0, 0, 0.4)',
  glassBorder: 'rgba(255, 255, 255, 0.1)',
  glassHighlight: 'rgba(255, 255, 255, 0.06)',
  
  // Text
  textPrimary: 'rgba(255, 255, 255, 1)',
  textSecondary: 'rgba(255, 255, 255, 0.7)',
  textMuted: 'rgba(255, 255, 255, 0.5)',
  textDisabled: 'rgba(255, 255, 255, 0.3)',
  
  // Accent - Profit/Loss
  profit: 'rgb(51, 242, 128)',       // Bright green
  profitMuted: 'rgba(51, 242, 128, 0.5)',
  loss: 'rgb(255, 89, 89)',          // Bright red
  lossMuted: 'rgba(255, 89, 89, 0.5)',
  
  // Slot accents (warm to cool progression)
  slotAsset: 'rgb(255, 115, 102)',    // Coral
  slotLeverage: 'rgb(255, 191, 77)',  // Gold
  slotSide: 'rgb(102, 217, 255)',     // Cyan
  
  // Status
  live: '#FF3B30',  // Live indicator red
}
```

---

## 3. Backgrounds & Premium Gradients

### Main App Background

The app uses a gradient image (`gradient-1972.png`) with overlay gradients. For web:

```tsx
// src/components/PremiumBackground.tsx
export function PremiumBackground() {
  return (
    <div className="fixed inset-0 -z-10">
      {/* Base black */}
      <div className="absolute inset-0 bg-black" />
      
      {/* Gradient image - use your gradient-1972.png */}
      <div 
        className="absolute inset-0 bg-cover bg-center"
        style={{ backgroundImage: 'url(/gradient-1972.png)' }}
      />
      
      {/* Darkening overlay gradient */}
      <div 
        className="absolute inset-0"
        style={{
          background: `linear-gradient(
            to bottom,
            rgba(0, 0, 0, 0.5) 0%,
            rgba(0, 0, 0, 0.25) 50%,
            rgba(0, 0, 0, 0.4) 100%
          )`
        }}
      />
      
      {/* Center vignette for focus */}
      <div 
        className="absolute inset-0"
        style={{
          background: `radial-gradient(
            circle at center,
            rgba(0, 0, 0, 0.15) 0%,
            rgba(0, 0, 0, 0.4) 70%
          )`
        }}
      />
    </div>
  )
}
```

### CSS Alternative (Pure CSS Gradient)

```css
.premium-bg {
  background: 
    radial-gradient(circle at 50% 50%, rgba(0,0,0,0.15) 0%, rgba(0,0,0,0.4) 70%),
    linear-gradient(to bottom, rgba(0,0,0,0.5), rgba(0,0,0,0.25) 50%, rgba(0,0,0,0.4)),
    linear-gradient(135deg, #1a0a2e 0%, #16213e 25%, #0f3460 50%, #1a1a2e 75%, #0d0d0d 100%);
}
```

---

## 4. Glass Container Styles

### Premium Glass Card (No Borders - Shadow-Based)

```tsx
// src/components/ui/GlassCard.tsx
import { cn } from '@/lib/utils'

interface GlassCardProps {
  children: React.ReactNode
  className?: string
  intensity?: 'subtle' | 'medium' | 'elevated'
  glowColor?: string
}

export function GlassCard({ 
  children, 
  className,
  intensity = 'medium',
  glowColor
}: GlassCardProps) {
  const shadowStyles = {
    subtle: 'shadow-[0_1px_2px_rgba(0,0,0,0.15),0_12px_16px_rgba(0,0,0,0.25)]',
    medium: 'shadow-[0_1px_2px_rgba(0,0,0,0.15),0_16px_24px_rgba(0,0,0,0.35)]',
    elevated: 'shadow-[0_1px_2px_rgba(0,0,0,0.15),0_24px_32px_rgba(0,0,0,0.45)]',
  }

  return (
    <div className={cn('relative', className)}>
      {/* Optional glow effect */}
      {glowColor && (
        <div 
          className="absolute inset-0 rounded-2xl blur-3xl opacity-25 scale-105 -z-10"
          style={{ backgroundColor: glowColor }}
        />
      )}
      
      <div className={cn(
        'relative rounded-2xl overflow-hidden',
        shadowStyles[intensity]
      )}>
        {/* Base dark fill */}
        <div className="absolute inset-0 bg-black/45" />
        
        {/* Frosted glass layer */}
        <div className="absolute inset-0 backdrop-blur-xl bg-white/[0.03]" />
        
        {/* Top highlight (light catch) */}
        <div 
          className="absolute inset-0 pointer-events-none"
          style={{
            background: 'linear-gradient(to bottom, rgba(255,255,255,0.06) 0%, transparent 30%)'
          }}
        />
        
        {/* Content */}
        <div className="relative z-10">
          {children}
        </div>
      </div>
    </div>
  )
}
```

### Glow Container (For Interactive Elements)

```tsx
// src/components/ui/GlowContainer.tsx
interface GlowContainerProps {
  children: React.ReactNode
  glowColor: string
  intensity?: number
  className?: string
}

export function GlowContainer({
  children,
  glowColor,
  intensity = 0.5,
  className
}: GlowContainerProps) {
  return (
    <div className={cn('relative', className)}>
      {/* Ambient glow */}
      <div 
        className="absolute inset-0 rounded-2xl blur-2xl scale-105 -z-10"
        style={{ 
          backgroundColor: glowColor,
          opacity: intensity * 0.4 
        }}
      />
      
      <div className="relative rounded-2xl overflow-hidden shadow-glass">
        {/* Base container */}
        <div className="absolute inset-0 bg-black/50" />
        
        {/* Glass effect */}
        <div className="absolute inset-0 backdrop-blur-xl bg-white/[0.05]" />
        
        {/* Inner edge glow */}
        <div 
          className="absolute inset-0 pointer-events-none"
          style={{
            background: `radial-gradient(circle at top, ${glowColor}15 0%, transparent 60%)`
          }}
        />
        
        <div className="relative z-10">{children}</div>
      </div>
    </div>
  )
}
```

### Inset Container (For Input Fields)

```tsx
// src/components/ui/InsetField.tsx
export function InsetField({ children, className }: { children: React.ReactNode, className?: string }) {
  return (
    <div className={cn('relative rounded-xl overflow-hidden', className)}>
      {/* Inset shadow effect */}
      <div className="absolute inset-0 bg-black/50" />
      
      {/* Inner shadow simulation */}
      <div 
        className="absolute inset-0 pointer-events-none"
        style={{
          background: `linear-gradient(
            to bottom,
            rgba(0,0,0,0.3) 0%,
            transparent 30%,
            transparent 70%,
            rgba(255,255,255,0.02) 100%
          )`
        }}
      />
      
      <div className="relative z-10">{children}</div>
    </div>
  )
}
```

---

## 5. Core Components

### 5.1 Slot Machine

```tsx
// src/components/SlotMachine.tsx
import { motion, AnimatePresence } from 'framer-motion'
import { useGameStore } from '@/stores/gameStore'

const SPIN_SYMBOLS = {
  ASSET: ['BTC', 'ETH', 'SOL', '???'],
  LEVERAGE: ['500x', '600x', '700x', '800x', '900x', '1000x', '???'],
  SIDE: ['LONG', 'SHORT', '???'],
}

const SLOT_COLORS = {
  ASSET: 'rgb(255, 115, 102)',
  LEVERAGE: 'rgb(255, 191, 77)',
  SIDE: 'rgb(102, 217, 255)',
}

interface SlotContainerProps {
  title: 'ASSET' | 'LEVERAGE' | 'SIDE'
  value?: string
  isLocked: boolean
  isRevealed: boolean
  isSpinning: boolean
}

function SlotContainer({ title, value, isLocked, isRevealed, isSpinning }: SlotContainerProps) {
  const color = SLOT_COLORS[title]
  const symbols = SPIN_SYMBOLS[title]

  return (
    <div className="flex flex-col items-center gap-1.5">
      {/* Title */}
      <span 
        className="text-[10px] font-black tracking-[1.5px] text-white/70"
      >
        {title}
      </span>
      
      {/* Slot container */}
      <div className="relative">
        {/* Glow when locked/revealed */}
        <AnimatePresence>
          {(isLocked || isRevealed) && (
            <motion.div
              initial={{ opacity: 0, scale: 0.9 }}
              animate={{ opacity: 0.6, scale: 1.1 }}
              exit={{ opacity: 0 }}
              className="absolute inset-0 rounded-2xl blur-xl"
              style={{ backgroundColor: color }}
            />
          )}
        </AnimatePresence>
        
        {/* Main container */}
        <div 
          className="relative w-[100px] h-[75px] rounded-2xl overflow-hidden"
          style={{
            boxShadow: (isLocked || isRevealed) 
              ? `0 1px 2px rgba(0,0,0,0.2), 0 12px 16px rgba(0,0,0,0.4), 0 4px 16px ${color}40`
              : '0 1px 2px rgba(0,0,0,0.2), 0 12px 16px rgba(0,0,0,0.4)'
          }}
        >
          {/* Base fill */}
          <div className="absolute inset-0 bg-black/50" />
          
          {/* Frosted glass */}
          <div className="absolute inset-0 backdrop-blur-xl bg-white/[0.03]" />
          
          {/* Top highlight */}
          <div 
            className="absolute inset-0"
            style={{
              background: `linear-gradient(to bottom, rgba(255,255,255,${(isLocked || isRevealed) ? 0.08 : 0.04}) 0%, transparent 40%)`
            }}
          />
          
          {/* Inner color glow when active */}
          {(isLocked || isRevealed) && (
            <div 
              className="absolute inset-0"
              style={{
                background: `radial-gradient(circle at center, ${color}26 0%, transparent 70%)`
              }}
            />
          )}
          
          {/* Content */}
          <div className="relative h-full flex flex-col items-center justify-center">
            {/* Lock icon */}
            <AnimatePresence>
              {isLocked && !isRevealed && (
                <motion.div
                  initial={{ scale: 0.5, opacity: 0 }}
                  animate={{ scale: 1, opacity: 1 }}
                  exit={{ scale: 0.5, opacity: 0 }}
                  className="absolute top-2"
                >
                  <svg 
                    className="w-3 h-3"
                    style={{ color }}
                    fill="currentColor"
                    viewBox="0 0 20 20"
                  >
                    <path fillRule="evenodd" d="M5 9V7a5 5 0 0110 0v2a2 2 0 012 2v5a2 2 0 01-2 2H5a2 2 0 01-2-2v-5a2 2 0 012-2zm8-2v2H7V7a3 3 0 016 0z" />
                  </svg>
                </motion.div>
              )}
            </AnimatePresence>
            
            {/* Value display */}
            {isRevealed && value ? (
              <motion.span
                initial={{ scale: 0.6, opacity: 0 }}
                animate={{ scale: 1, opacity: 1 }}
                className="text-xl font-black text-white"
                style={{ textShadow: `0 0 20px ${color}` }}
              >
                {value}
              </motion.span>
            ) : isSpinning ? (
              <SpinningText symbols={symbols} />
            ) : (
              <span className="text-[22px] font-black text-white/90">???</span>
            )}
          </div>
          
          {/* Shimmer effect when spinning */}
          {isSpinning && (
            <div className="absolute inset-0 overflow-hidden">
              <motion.div
                className="absolute inset-y-0 w-1/2"
                style={{
                  background: 'linear-gradient(90deg, transparent, rgba(255,255,255,0.2), transparent)'
                }}
                animate={{ x: ['-100%', '200%'] }}
                transition={{ duration: 0.6, repeat: Infinity, ease: 'linear' }}
              />
            </div>
          )}
        </div>
      </div>
    </div>
  )
}

function SpinningText({ symbols }: { symbols: string[] }) {
  const [currentIndex, setCurrentIndex] = useState(0)
  
  useEffect(() => {
    const interval = setInterval(() => {
      setCurrentIndex(prev => (prev + 1) % symbols.length)
    }, 80)
    return () => clearInterval(interval)
  }, [symbols.length])
  
  return (
    <div className="h-[30px] overflow-hidden">
      <motion.div
        className="flex flex-col items-center"
        animate={{ y: -currentIndex * 24 }}
        transition={{ duration: 0.08, ease: 'linear' }}
      >
        {symbols.map((symbol, i) => (
          <span 
            key={i}
            className="h-6 text-lg font-black text-white/80"
          >
            {symbol}
          </span>
        ))}
      </motion.div>
    </div>
  )
}

export function SlotMachine() {
  const { spinProgress, currentTrade, isSpinning, isRevealing } = useGameStore()
  
  return (
    <div className="flex gap-3 px-3">
      <SlotContainer
        title="ASSET"
        value={currentTrade?.asset}
        isLocked={['assetLocked', 'leverageLocked', 'directionLocked', 'complete'].includes(spinProgress) && !isRevealing}
        isRevealed={['assetRevealed', 'leverageRevealed', 'directionRevealed', 'fullyRevealed'].includes(spinProgress)}
        isSpinning={isSpinning && ['idle', 'spinning'].includes(spinProgress)}
      />
      
      <SlotContainer
        title="LEVERAGE"
        value={currentTrade?.leverage}
        isLocked={['leverageLocked', 'directionLocked', 'complete'].includes(spinProgress) && !isRevealing}
        isRevealed={['leverageRevealed', 'directionRevealed', 'fullyRevealed'].includes(spinProgress)}
        isSpinning={isSpinning && ['idle', 'spinning', 'assetLocked'].includes(spinProgress)}
      />
      
      <SlotContainer
        title="SIDE"
        value={currentTrade?.direction}
        isLocked={['directionLocked', 'complete'].includes(spinProgress) && !isRevealing}
        isRevealed={['directionRevealed', 'fullyRevealed'].includes(spinProgress)}
        isSpinning={isSpinning && ['idle', 'spinning', 'assetLocked', 'leverageLocked'].includes(spinProgress)}
      />
    </div>
  )
}
```

### 5.2 Rolling Number Display

```tsx
// src/components/RollingNumber.tsx
import { motion, useSpring, useTransform } from 'framer-motion'
import { useEffect, useState } from 'react'

interface RollingNumberProps {
  value: number
  prefix?: string
  suffix?: string
  decimals?: number
  className?: string
  size?: 'sm' | 'md' | 'lg' | 'xl'
}

const SIZES = {
  sm: { fontSize: 14, digitWidth: 9, height: 18 },
  md: { fontSize: 18, digitWidth: 12, height: 22 },
  lg: { fontSize: 28, digitWidth: 18, height: 34 },
  xl: { fontSize: 40, digitWidth: 26, height: 48 },
}

function RollingDigit({ digit, size }: { digit: number, size: keyof typeof SIZES }) {
  const { fontSize, digitWidth, height } = SIZES[size]
  const y = useSpring(0, { stiffness: 200, damping: 20 })
  
  useEffect(() => {
    y.set(-digit * height)
  }, [digit, height, y])
  
  return (
    <div 
      className="overflow-hidden"
      style={{ width: digitWidth, height }}
    >
      <motion.div style={{ y }}>
        {[0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(num => (
          <div 
            key={num}
            className="font-black"
            style={{ fontSize, height, lineHeight: `${height}px` }}
          >
            {num}
          </div>
        ))}
      </motion.div>
    </div>
  )
}

export function RollingNumber({
  value,
  prefix = '',
  suffix = '',
  decimals = 0,
  className = '',
  size = 'lg'
}: RollingNumberProps) {
  const { fontSize } = SIZES[size]
  const absValue = Math.abs(value)
  const formatted = absValue.toFixed(decimals)
  const [whole, decimal] = formatted.split('.')
  const digits = whole.split('').map(d => parseInt(d))
  const decimalDigits = decimal?.split('').map(d => parseInt(d)) || []
  
  return (
    <div className={`flex items-center text-white ${className}`}>
      {/* Prefix (sign, currency) */}
      {prefix && (
        <span className="font-black" style={{ fontSize }}>{prefix}</span>
      )}
      
      {/* Sign for negative */}
      {value < 0 && (
        <span className="font-black" style={{ fontSize }}>-</span>
      )}
      
      {/* Whole digits */}
      {digits.map((digit, i) => (
        <RollingDigit key={`w${i}`} digit={digit} size={size} />
      ))}
      
      {/* Decimal point */}
      {decimals > 0 && (
        <span className="font-black" style={{ fontSize }}>.</span>
      )}
      
      {/* Decimal digits */}
      {decimalDigits.map((digit, i) => (
        <RollingDigit key={`d${i}`} digit={digit} size={size} />
      ))}
      
      {/* Suffix */}
      {suffix && (
        <span className="font-black" style={{ fontSize }}>{suffix}</span>
      )}
    </div>
  )
}
```

### 5.3 Bet Controls

```tsx
// src/components/BetControls.tsx
import { motion } from 'framer-motion'
import { useGameStore } from '@/stores/gameStore'
import { RollingNumber } from './RollingNumber'
import { vibrate } from '@/lib/haptics'

const BET_PRESETS = [10, 50, 100]

export function BetControls() {
  const { balance, betAmount, setBetAmount, isSpinning, hasActiveTrade, placeBet } = useGameStore()
  const [sliderValue, setSliderValue] = useState(betAmount)
  const [glowPulse, setGlowPulse] = useState(0.5)
  
  const MIN_BET = 1
  const MAX_BET = 500
  const progress = (sliderValue - MIN_BET) / (MAX_BET - MIN_BET)
  
  useEffect(() => {
    setBetAmount(Math.round(sliderValue))
  }, [sliderValue, setBetAmount])
  
  // Pulsing glow animation
  useEffect(() => {
    const interval = setInterval(() => {
      setGlowPulse(prev => prev === 0.5 ? 1 : 0.5)
    }, 2000)
    return () => clearInterval(interval)
  }, [])
  
  const handlePreset = (amount: number) => {
    vibrate('selection')
    setSliderValue(amount)
  }
  
  const handleSpin = () => {
    if (isSpinning || balance < betAmount || hasActiveTrade) return
    vibrate('heavy')
    placeBet()
  }
  
  return (
    <div className="flex flex-col gap-5 px-6">
      {/* Balance & Bet Amount */}
      <div className="flex justify-between items-end">
        <div className="flex flex-col gap-0.5">
          <span className="text-[9px] font-bold tracking-widest text-white/40">BALANCE</span>
          <div className="flex items-center gap-1">
            <div className="w-1.5 h-1.5 rounded-full bg-profit" />
            <span className="text-base font-bold text-white">${balance.toFixed(0)}</span>
          </div>
        </div>
        
        <div className="flex flex-col items-end gap-0.5">
          <span className="text-[9px] font-bold tracking-widest text-white/40">BET AMOUNT</span>
          <RollingNumber value={betAmount} prefix="$" size="md" />
        </div>
      </div>
      
      {/* Custom Slider */}
      <div 
        className="relative h-6 touch-none"
        onPointerDown={(e) => {
          const rect = e.currentTarget.getBoundingClientRect()
          const handleMove = (e: PointerEvent) => {
            const x = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width))
            setSliderValue(MIN_BET + (MAX_BET - MIN_BET) * x)
          }
          handleMove(e.nativeEvent)
          
          const handleUp = () => {
            window.removeEventListener('pointermove', handleMove)
            window.removeEventListener('pointerup', handleUp)
          }
          window.addEventListener('pointermove', handleMove)
          window.addEventListener('pointerup', handleUp)
        }}
      >
        {/* Track background */}
        <div className="absolute inset-y-2 inset-x-0 rounded-full bg-white/10" />
        
        {/* Filled track */}
        <div 
          className="absolute inset-y-2 left-0 rounded-full"
          style={{
            width: `${progress * 100}%`,
            background: 'linear-gradient(to right, rgba(255,255,255,0.6), rgba(255,255,255,0.4))'
          }}
        />
        
        {/* Thumb */}
        <div 
          className="absolute top-0 w-6 h-6 -ml-3 rounded-full bg-white shadow-lg"
          style={{ left: `${progress * 100}%` }}
        />
      </div>
      
      {/* Preset Buttons */}
      <div className="flex gap-3">
        {BET_PRESETS.map(amount => {
          const isSelected = Math.abs(betAmount - amount) < 0.01
          const isDisabled = balance < amount
          
          return (
            <button
              key={amount}
              onClick={() => handlePreset(amount)}
              disabled={isDisabled}
              className={`
                flex-1 h-10 rounded-xl font-bold text-sm transition-all
                ${isSelected 
                  ? 'bg-black/50 text-white shadow-glass' 
                  : 'bg-black/35 text-white/70'}
                ${isDisabled ? 'opacity-30' : ''}
              `}
              style={{
                backdropFilter: 'blur(10px)',
              }}
            >
              ${amount}
            </button>
          )
        })}
      </div>
      
      {/* Spin Button */}
      <div className="flex flex-col items-center gap-2">
        <motion.button
          onClick={handleSpin}
          disabled={isSpinning || balance < betAmount || hasActiveTrade}
          className="relative w-[100px] h-[100px]"
          whileTap={{ scale: 0.92 }}
          transition={{ duration: 0.08 }}
        >
          {/* Outer glow */}
          {!isSpinning && (
            <motion.div 
              className="absolute inset-0 -m-2 rounded-full bg-white blur-3xl"
              animate={{ opacity: [0.25, 0.5, 0.25] }}
              transition={{ duration: 2, repeat: Infinity }}
            />
          )}
          
          {/* Button */}
          <div className="relative w-full h-full rounded-full overflow-hidden shadow-glass-elevated">
            {/* Base fill */}
            <div className={`absolute inset-0 ${isSpinning ? 'bg-black/30' : 'bg-black/50'}`} />
            
            {/* Frosted glass */}
            <div className="absolute inset-0 backdrop-blur-xl bg-white/[0.04]" />
            
            {/* Top highlight */}
            <div 
              className="absolute inset-0"
              style={{
                background: `linear-gradient(to bottom, rgba(255,255,255,${isSpinning ? 0.03 : 0.1}) 0%, transparent 50%)`
              }}
            />
            
            {/* Content */}
            <div className="absolute inset-0 flex items-center justify-center">
              {isSpinning ? (
                <div className="w-8 h-8 border-2 border-white/30 border-t-white rounded-full animate-spin" />
              ) : (
                <img src="/hitone-logo-white.png" alt="Hit" className="w-14 h-14" />
              )}
            </div>
          </div>
        </motion.button>
      </div>
    </div>
  )
}
```

### 5.4 PNL Chart with Live Updates

```tsx
// src/components/LiveChart.tsx
import { useRef, useEffect, useState } from 'react'
import { motion, AnimatePresence } from 'framer-motion'
import { useGameStore } from '@/stores/gameStore'
import { RollingNumber } from './RollingNumber'

interface LiveChartProps {
  overlayText?: string
  overlayType?: 'buy' | 'sell'
}

export function LiveChart({ overlayText, overlayType }: LiveChartProps) {
  const { currentPNL, betAmount, positionMultiplier, currentTrade } = useGameStore()
  const [tickHistory, setTickHistory] = useState<number[]>([])
  const [elapsedTime, setElapsedTime] = useState(0)
  const canvasRef = useRef<HTMLCanvasElement>(null)
  
  const effectiveBet = betAmount * positionMultiplier
  const isProfitable = currentPNL >= 0
  const accentColor = isProfitable ? 'rgb(51, 242, 128)' : 'rgb(255, 89, 89)'
  const pnlPercent = (currentPNL / effectiveBet) * 100
  
  // Update tick history
  useEffect(() => {
    const interval = setInterval(() => {
      setTickHistory(prev => {
        const normalized = Math.max(-1, Math.min(1, currentPNL / (effectiveBet * 0.5)))
        const newTicks = [...prev, normalized]
        if (newTicks.length > 60) newTicks.shift()
        return newTicks
      })
      
      if (currentTrade) {
        setElapsedTime(Date.now() - currentTrade.timestamp.getTime())
      }
    }, 1000 / 30) // 30fps
    
    return () => clearInterval(interval)
  }, [currentPNL, effectiveBet, currentTrade])
  
  // Draw chart
  useEffect(() => {
    const canvas = canvasRef.current
    if (!canvas || tickHistory.length < 2) return
    
    const ctx = canvas.getContext('2d')!
    const { width, height } = canvas
    const stepX = width / 59
    const centerY = height / 2
    
    ctx.clearRect(0, 0, width, height)
    
    // Draw grid
    ctx.strokeStyle = 'rgba(255,255,255,0.04)'
    ctx.lineWidth = 0.5
    for (let i = 0; i < 5; i++) {
      const y = (height / 4) * i
      ctx.beginPath()
      ctx.moveTo(0, y)
      ctx.lineTo(width, y)
      ctx.stroke()
    }
    
    // Draw entry line
    ctx.strokeStyle = 'rgba(255,255,255,0.15)'
    ctx.setLineDash([4, 4])
    ctx.beginPath()
    ctx.moveTo(0, centerY)
    ctx.lineTo(width, centerY)
    ctx.stroke()
    ctx.setLineDash([])
    
    // Create gradient fill
    const gradient = ctx.createLinearGradient(0, isProfitable ? 0 : height, 0, centerY)
    gradient.addColorStop(0, `${accentColor}4D`) // 30% opacity
    gradient.addColorStop(1, 'transparent')
    
    // Draw fill
    ctx.beginPath()
    ctx.moveTo(0, centerY)
    tickHistory.forEach((tick, i) => {
      const x = i * stepX
      const y = centerY - tick * (height * 0.4)
      ctx.lineTo(x, y)
    })
    ctx.lineTo((tickHistory.length - 1) * stepX, centerY)
    ctx.closePath()
    ctx.fillStyle = gradient
    ctx.fill()
    
    // Draw line
    ctx.beginPath()
    tickHistory.forEach((tick, i) => {
      const x = i * stepX
      const y = centerY - tick * (height * 0.4)
      if (i === 0) ctx.moveTo(x, y)
      else ctx.lineTo(x, y)
    })
    ctx.strokeStyle = accentColor
    ctx.lineWidth = 2.5
    ctx.lineCap = 'round'
    ctx.lineJoin = 'round'
    ctx.stroke()
    
    // Draw dot at end
    const lastTick = tickHistory[tickHistory.length - 1]
    const dotX = (tickHistory.length - 1) * stepX
    const dotY = centerY - lastTick * (height * 0.4)
    
    // Glow
    ctx.beginPath()
    ctx.arc(dotX, dotY, 10, 0, Math.PI * 2)
    const glowGradient = ctx.createRadialGradient(dotX, dotY, 0, dotX, dotY, 10)
    glowGradient.addColorStop(0, accentColor)
    glowGradient.addColorStop(1, 'transparent')
    ctx.fillStyle = glowGradient
    ctx.fill()
    
    // Dot
    ctx.beginPath()
    ctx.arc(dotX, dotY, 5, 0, Math.PI * 2)
    ctx.fillStyle = accentColor
    ctx.fill()
    
  }, [tickHistory, isProfitable, accentColor])
  
  const formatTime = (ms: number) => {
    const seconds = Math.floor(ms / 1000)
    const minutes = Math.floor(seconds / 60)
    const tenths = Math.floor((ms % 1000) / 100)
    if (minutes > 0) return `${minutes}:${(seconds % 60).toString().padStart(2, '0')}.${tenths}`
    return `${seconds}.${tenths}s`
  }
  
  return (
    <div className="relative mx-4">
      {/* Ambient glow */}
      <div 
        className="absolute inset-0 rounded-3xl blur-3xl opacity-25 scale-105 -z-10"
        style={{ backgroundColor: accentColor }}
      />
      
      {/* Main container */}
      <div className="relative rounded-3xl overflow-hidden shadow-glass">
        {/* Base */}
        <div className="absolute inset-0 bg-black/50" />
        <div className="absolute inset-0 backdrop-blur-xl bg-white/[0.025]" />
        <div 
          className="absolute inset-0"
          style={{
            background: `linear-gradient(to bottom, rgba(255,255,255,0.06) 0%, transparent 30%)`
          }}
        />
        <div 
          className="absolute inset-0"
          style={{
            background: `radial-gradient(circle at top, ${accentColor}1A 0%, transparent 60%)`
          }}
        />
        
        {/* Content */}
        <div className="relative z-10">
          {/* Top: PNL Section */}
          <div className="flex justify-between items-start px-5 py-4">
            {/* Left: Status */}
            <div className="flex flex-col gap-1">
              <div className="flex items-center gap-1.5">
                <div 
                  className="w-2 h-2 rounded-full"
                  style={{ 
                    backgroundColor: accentColor,
                    boxShadow: `0 0 8px ${accentColor}`
                  }}
                />
                <span 
                  className="text-[9px] font-black tracking-wide"
                  style={{ color: accentColor }}
                >
                  {isProfitable ? 'WINNING' : 'LOSING'}
                </span>
              </div>
              
              <div className="flex items-center gap-1 text-white/40">
                <svg className="w-2.5 h-2.5" fill="currentColor" viewBox="0 0 20 20">
                  <path fillRule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z" />
                </svg>
                <span className="text-[11px] font-bold font-mono text-white/60">
                  {formatTime(elapsedTime)}
                </span>
              </div>
            </div>
            
            {/* Right: PNL Amount */}
            <div className="flex flex-col items-end gap-0.5">
              <span className="text-[8px] font-bold tracking-wide text-white/40">LIVE</span>
              <RollingNumber 
                value={currentPNL}
                prefix={`${currentPNL >= 0 ? '+' : ''}$`}
                decimals={2}
                size="lg"
              />
              <div 
                className="flex items-center gap-1 text-sm font-bold"
                style={{ color: accentColor }}
              >
                <svg 
                  className="w-2.5 h-2.5" 
                  fill="currentColor" 
                  viewBox="0 0 20 20"
                >
                  <path 
                    fillRule="evenodd" 
                    d={isProfitable 
                      ? "M12 7a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0V8.414l-4.293 4.293a1 1 0 01-1.414 0L8 10.414l-4.293 4.293a1 1 0 01-1.414-1.414l5-5a1 1 0 011.414 0L11 10.586 14.586 7H12z"
                      : "M12 13a1 1 0 100 2h5a1 1 0 001-1V9a1 1 0 10-2 0v2.586l-4.293-4.293a1 1 0 00-1.414 0L8 9.586 3.707 5.293a1 1 0 00-1.414 1.414l5 5a1 1 0 001.414 0L11 9.414 14.586 13H12z"
                    } 
                  />
                </svg>
                <span>{Math.abs(pnlPercent).toFixed(1)}%</span>
              </div>
            </div>
          </div>
          
          {/* Divider */}
          <div className="mx-4 h-px bg-white/10" />
          
          {/* Chart Canvas */}
          <div className="p-4">
            <canvas
              ref={canvasRef}
              width={320}
              height={120}
              className="w-full"
            />
          </div>
        </div>
        
        {/* Buy/Sell Overlay */}
        <AnimatePresence>
          {overlayText && (
            <motion.div
              initial={{ opacity: 0, scale: 0.5 }}
              animate={{ opacity: 1, scale: 1 }}
              exit={{ opacity: 0, scale: 1.2 }}
              className="absolute inset-0 flex flex-col items-center justify-center bg-black/40 backdrop-blur-sm z-20"
            >
              <svg 
                className="w-8 h-8 mb-2"
                style={{ color: overlayType === 'buy' ? 'rgb(51, 242, 128)' : 'rgb(255, 89, 89)' }}
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path 
                  fillRule="evenodd" 
                  d={overlayType === 'buy'
                    ? "M10 18a8 8 0 100-16 8 8 0 000 16zm1-11a1 1 0 10-2 0v3.586L7.707 9.293a1 1 0 00-1.414 1.414l3 3a1 1 0 001.414 0l3-3a1 1 0 00-1.414-1.414L11 10.586V7z"
                    : "M10 18a8 8 0 100-16 8 8 0 000 16zm1-13a1 1 0 10-2 0v3.586L7.707 7.293a1 1 0 00-1.414 1.414l3 3a1 1 0 001.414 0l3-3a1 1 0 00-1.414-1.414L11 9.586V5z"
                  }
                />
              </svg>
              <span className="text-xs font-black tracking-wider text-white/70">
                {overlayType === 'buy' ? 'BUYING' : 'SOLD'}
              </span>
              <span 
                className="text-2xl font-black"
                style={{ color: overlayType === 'buy' ? 'rgb(51, 242, 128)' : 'rgb(255, 89, 89)' }}
              >
                {overlayText}
              </span>
            </motion.div>
          )}
        </AnimatePresence>
      </div>
    </div>
  )
}
```

---

## 6. Animations

### 6.1 Spring Configurations

```typescript
// src/lib/animations.ts
export const springs = {
  // Quick bounce for buttons
  button: { type: 'spring', stiffness: 500, damping: 30 },
  
  // Smooth for panels/cards
  panel: { type: 'spring', stiffness: 300, damping: 35 },
  
  // Snappy for slots
  slot: { type: 'spring', stiffness: 400, damping: 25 },
  
  // Soft for modals
  modal: { type: 'spring', stiffness: 200, damping: 25 },
  
  // Rolling numbers
  number: { type: 'spring', stiffness: 80, damping: 12 },
}

export const transitions = {
  // Fast ease for hover states
  hover: { duration: 0.08, ease: 'easeOut' },
  
  // Quick for micro-interactions
  quick: { duration: 0.15, ease: [0.25, 0.1, 0.25, 1] },
  
  // Standard for most animations
  standard: { duration: 0.3, ease: [0.25, 0.1, 0.25, 1] },
}
```

### 6.2 Staggered Children Animation

```tsx
// For Trade Recap cards appearing sequentially
const containerVariants = {
  hidden: { opacity: 0 },
  visible: {
    opacity: 1,
    transition: {
      staggerChildren: 0.2,
      delayChildren: 0.1,
    }
  }
}

const itemVariants = {
  hidden: { opacity: 0, scale: 0.8, y: 20 },
  visible: { 
    opacity: 1, 
    scale: 1, 
    y: 0,
    transition: springs.panel
  }
}

// Usage
<motion.div variants={containerVariants} initial="hidden" animate="visible">
  <motion.div variants={itemVariants}>Card 1</motion.div>
  <motion.div variants={itemVariants}>Card 2</motion.div>
</motion.div>
```

### 6.3 Button Press Animation

```tsx
// src/components/ui/PressableButton.tsx
import { motion } from 'framer-motion'

export function PressableButton({ children, onClick, disabled, className }) {
  return (
    <motion.button
      onClick={onClick}
      disabled={disabled}
      className={className}
      whileTap={{ scale: 0.97 }}
      transition={{ duration: 0.08 }}
    >
      {children}
    </motion.button>
  )
}
```

### 6.4 Glow Pulse Animation

```css
/* For pulsing glow effects */
@keyframes glow-pulse {
  0%, 100% { opacity: 0.5; }
  50% { opacity: 1; }
}

.glow-pulse {
  animation: glow-pulse 2s ease-in-out infinite;
}
```

---

## 7. State Management

### Zustand Store

```typescript
// src/stores/gameStore.ts
import { create } from 'zustand'

type SpinProgress = 
  | 'idle' 
  | 'spinning' 
  | 'assetLocked' 
  | 'leverageLocked' 
  | 'directionLocked'
  | 'complete'
  | 'revealing'
  | 'assetRevealed'
  | 'leverageRevealed'
  | 'directionRevealed'
  | 'fullyRevealed'

interface MysteryTrade {
  id: string
  betAmount: number
  timestamp: Date
  asset: string
  leverage: string
  direction: string
}

interface GameState {
  // Balance & Bet
  balance: number
  betAmount: number
  setBetAmount: (amount: number) => void
  
  // Spin State
  isSpinning: boolean
  spinProgress: SpinProgress
  
  // Trade
  currentTrade: MysteryTrade | null
  hasActiveTrade: boolean
  isRevealing: boolean
  
  // PNL
  currentPNL: number
  currentPNLPercent: number
  finalPNL: number
  realizedPNL: number
  
  // Position
  positionMultiplier: number
  entryPrice: number
  closePrice: number
  
  // Actions
  placeBet: () => void
  closePosition: () => void
  doubleDown: () => void
  sellHalf: () => void
  resetForNewSpin: () => void
}

const ASSETS = ['BTC', 'ETH', 'SOL']
const LEVERAGES = ['500x', '600x', '700x', '800x', '900x', '1000x']
const DIRECTIONS = ['LONG', 'SHORT']

export const useGameStore = create<GameState>((set, get) => ({
  balance: 10000,
  betAmount: 10,
  setBetAmount: (amount) => set({ betAmount: amount }),
  
  isSpinning: false,
  spinProgress: 'idle',
  
  currentTrade: null,
  hasActiveTrade: false,
  isRevealing: false,
  
  currentPNL: 0,
  currentPNLPercent: 0,
  finalPNL: 0,
  realizedPNL: 0,
  
  positionMultiplier: 1,
  entryPrice: 0,
  closePrice: 0,
  
  placeBet: async () => {
    const { balance, betAmount, isSpinning, hasActiveTrade } = get()
    if (isSpinning || balance < betAmount || hasActiveTrade) return
    
    set({ 
      balance: balance - betAmount,
      isSpinning: true, 
      spinProgress: 'spinning',
      positionMultiplier: 1,
      realizedPNL: 0,
    })
    
    // Generate random trade
    const trade: MysteryTrade = {
      id: crypto.randomUUID(),
      betAmount,
      timestamp: new Date(),
      asset: ASSETS[Math.floor(Math.random() * ASSETS.length)],
      leverage: LEVERAGES[Math.floor(Math.random() * LEVERAGES.length)],
      direction: DIRECTIONS[Math.floor(Math.random() * DIRECTIONS.length)],
    }
    
    set({ currentTrade: trade })
    
    // Animate slot locks
    await sleep(600)
    set({ spinProgress: 'assetLocked' })
    
    await sleep(450)
    set({ spinProgress: 'leverageLocked' })
    
    await sleep(450)
    set({ spinProgress: 'directionLocked' })
    
    await sleep(350)
    set({ 
      spinProgress: 'complete',
      isSpinning: false,
      hasActiveTrade: true,
    })
    
    // Start PNL updates (connect to WebSocket price feed)
    // ...
  },
  
  closePosition: async () => {
    const { currentPNL, positionMultiplier, betAmount, balance } = get()
    
    set({ 
      finalPNL: currentPNL,
      isRevealing: true,
      spinProgress: 'revealing',
    })
    
    // Animate reveals
    await sleep(400)
    set({ spinProgress: 'assetRevealed' })
    
    await sleep(600)
    set({ spinProgress: 'leverageRevealed' })
    
    await sleep(600)
    set({ spinProgress: 'directionRevealed' })
    
    // Update balance
    const effectiveBet = betAmount * positionMultiplier
    set({ 
      balance: balance + effectiveBet + currentPNL,
    })
  },
  
  doubleDown: () => {
    const { balance, betAmount, currentTrade, positionMultiplier } = get()
    if (!currentTrade || balance < betAmount) return
    
    set({
      balance: balance - betAmount,
      positionMultiplier: positionMultiplier + 1,
    })
  },
  
  sellHalf: () => {
    const { positionMultiplier, currentPNL, betAmount, balance, realizedPNL } = get()
    if (positionMultiplier <= 1) return
    
    const unitPNL = currentPNL / positionMultiplier
    const cashOut = betAmount + unitPNL
    
    set({
      balance: balance + cashOut,
      positionMultiplier: positionMultiplier - 1,
      currentPNL: currentPNL - unitPNL,
      realizedPNL: realizedPNL + unitPNL,
    })
    
    return cashOut
  },
  
  resetForNewSpin: () => {
    set({
      currentTrade: null,
      currentPNL: 0,
      currentPNLPercent: 0,
      finalPNL: 0,
      realizedPNL: 0,
      spinProgress: 'idle',
      hasActiveTrade: false,
      isRevealing: false,
      positionMultiplier: 1,
    })
  },
}))

const sleep = (ms: number) => new Promise(r => setTimeout(r, ms))
```

---

## 8. PWA Considerations

### Web Haptics

```typescript
// src/lib/haptics.ts
type HapticType = 'light' | 'medium' | 'heavy' | 'selection' | 'success' | 'warning' | 'error'

const PATTERNS: Record<HapticType, number[]> = {
  light: [10],
  medium: [20],
  heavy: [30],
  selection: [5],
  success: [10, 50, 20],
  warning: [30, 50, 30],
  error: [50, 50, 50, 50],
}

export function vibrate(type: HapticType = 'light') {
  if (!navigator.vibrate) return
  navigator.vibrate(PATTERNS[type])
}

// Slot-specific haptics
export const haptics = {
  spinStart: () => vibrate('heavy'),
  slotLock: () => vibrate('medium'),
  slotReveal: () => vibrate('light'),
  tradeComplete: () => vibrate('success'),
  positionClosed: () => vibrate('warning'),
  buttonPress: () => vibrate('light'),
  selection: () => vibrate('selection'),
  error: () => vibrate('error'),
}
```

### Service Worker & Offline Support

```typescript
// Already configured via vite-plugin-pwa
// Add custom caching strategies in vite.config.ts if needed

// For runtime caching:
workbox: {
  runtimeCaching: [
    {
      urlPattern: /^https:\/\/api\.binance\.com\/.*/i,
      handler: 'NetworkFirst',
      options: {
        cacheName: 'binance-api',
        expiration: { maxEntries: 10, maxAgeSeconds: 60 },
      },
    },
  ],
}
```

### Add to Home Screen Prompt

```tsx
// src/components/InstallPrompt.tsx
import { useState, useEffect } from 'react'

export function InstallPrompt() {
  const [deferredPrompt, setDeferredPrompt] = useState<any>(null)
  const [showPrompt, setShowPrompt] = useState(false)
  
  useEffect(() => {
    const handler = (e: Event) => {
      e.preventDefault()
      setDeferredPrompt(e)
      setShowPrompt(true)
    }
    
    window.addEventListener('beforeinstallprompt', handler)
    return () => window.removeEventListener('beforeinstallprompt', handler)
  }, [])
  
  const handleInstall = async () => {
    if (!deferredPrompt) return
    deferredPrompt.prompt()
    const { outcome } = await deferredPrompt.userChoice
    setDeferredPrompt(null)
    setShowPrompt(false)
  }
  
  if (!showPrompt) return null
  
  return (
    <div className="fixed bottom-20 left-4 right-4 p-4 rounded-2xl bg-black/80 backdrop-blur-xl">
      <p className="text-white text-sm mb-3">Install Hit for the best experience</p>
      <button 
        onClick={handleInstall}
        className="w-full py-3 rounded-xl bg-white text-black font-bold"
      >
        Add to Home Screen
      </button>
    </div>
  )
}
```

---

## 9. Live Activity Alternatives

Since PWAs cannot use iOS Live Activities, here are alternatives:

### 9.1 Web Push Notifications

```typescript
// src/lib/notifications.ts
export async function requestNotificationPermission() {
  if (!('Notification' in window)) return false
  
  const permission = await Notification.requestPermission()
  return permission === 'granted'
}

export function sendTradeNotification(
  asset: string,
  pnl: number,
  type: 'opened' | 'closed' | 'liquidated'
) {
  if (Notification.permission !== 'granted') return
  
  const titles = {
    opened: `🎰 Trade Opened: ${asset}`,
    closed: pnl >= 0 ? '🟢 Trade Closed' : '🔴 Trade Closed',
    liquidated: '💥 Position Liquidated',
  }
  
  new Notification(titles[type], {
    body: type === 'opened' 
      ? `Your mystery ${asset} trade is now live!`
      : `${pnl >= 0 ? '+' : ''}$${pnl.toFixed(2)}`,
    icon: '/icon-192.png',
    badge: '/badge-72.png',
    tag: 'trade-update',
    renotify: true,
  })
}
```

### 9.2 In-App Banner (When Backgrounded)

```tsx
// src/components/ActiveTradeBanner.tsx
export function ActiveTradeBanner() {
  const { hasActiveTrade, currentTrade, currentPNL } = useGameStore()
  const [isBackground, setIsBackground] = useState(false)
  
  useEffect(() => {
    const handleVisibility = () => setIsBackground(document.hidden)
    document.addEventListener('visibilitychange', handleVisibility)
    return () => document.removeEventListener('visibilitychange', handleVisibility)
  }, [])
  
  if (!hasActiveTrade || isBackground) return null
  
  // Show floating banner when scrolled away or on other screens
  return (
    <motion.div
      initial={{ y: -100 }}
      animate={{ y: 0 }}
      className="fixed top-0 left-0 right-0 z-50 p-3 bg-black/90 backdrop-blur-xl"
    >
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2">
          <div className="w-2 h-2 rounded-full bg-red-500 animate-pulse" />
          <span className="text-white text-sm font-bold">
            {currentTrade?.asset} {currentTrade?.leverage}
          </span>
        </div>
        <span 
          className="text-sm font-bold"
          style={{ color: currentPNL >= 0 ? 'rgb(51,242,128)' : 'rgb(255,89,89)' }}
        >
          {currentPNL >= 0 ? '+' : ''}${currentPNL.toFixed(2)}
        </span>
      </div>
    </motion.div>
  )
}
```

### 9.3 Document Title Updates

```typescript
// Update browser tab title with PNL
useEffect(() => {
  if (!hasActiveTrade) {
    document.title = 'Hit - Mystery Trading'
    return
  }
  
  const prefix = currentPNL >= 0 ? '🟢' : '🔴'
  const pnl = `${currentPNL >= 0 ? '+' : ''}$${currentPNL.toFixed(2)}`
  document.title = `${prefix} ${pnl} | Hit`
}, [hasActiveTrade, currentPNL])
```

---

## Project Structure

```
src/
├── components/
│   ├── ui/
│   │   ├── GlassCard.tsx
│   │   ├── GlowContainer.tsx
│   │   ├── InsetField.tsx
│   │   └── PressableButton.tsx
│   ├── SlotMachine.tsx
│   ├── BetControls.tsx
│   ├── LiveChart.tsx
│   ├── RollingNumber.tsx
│   ├── TradeRecap.tsx
│   ├── Sidebar.tsx
│   ├── Header.tsx
│   ├── PremiumBackground.tsx
│   └── screens/
│       ├── MainScreen.tsx
│       ├── LoginScreen.tsx
│       ├── ProfileScreen.tsx
│       ├── LeaderboardScreen.tsx
│       ├── StatsScreen.tsx
│       └── DepositScreen.tsx
├── stores/
│   └── gameStore.ts
├── lib/
│   ├── colors.ts
│   ├── animations.ts
│   ├── haptics.ts
│   ├── notifications.ts
│   ├── supabase.ts
│   └── privy.ts
├── hooks/
│   ├── usePriceFeed.ts
│   └── useAuth.ts
├── App.tsx
├── main.tsx
└── index.css
```

---

## Summary

This guide covers the core architecture and implementation patterns needed to recreate the Hit iOS app as a React Vite PWA. Key points:

1. **Glass/Frosted UI** - Use `backdrop-blur`, layered backgrounds, and multi-shadow depth
2. **No Borders** - Shadows and gradients define depth, not strokes
3. **Slot Animation** - Rolling text, shimmer effects, and spring-based locks
4. **Rolling Numbers** - Individual digit animation with spring physics
5. **Real-time Chart** - Canvas-based with tick history and glowing dot indicator
6. **Haptics** - Web Vibration API as fallback for native haptics
7. **PWA Features** - Service worker, push notifications, install prompt

The result should feel premium, responsive, and maintain the "mystery trading" vibe of the native app while working across all platforms as a Progressive Web App.

