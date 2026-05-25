# Slot Machine Animation & Design Guide

Complete guide to implementing the slot machine reveal animation with locking/unlocking effects. This document explains every component, animation, and design decision so you can recreate this in any application.

---

## Table of Contents

1. [Overview](#overview)
2. [Dependencies](#dependencies)
3. [Component Architecture](#component-architecture)
4. [Animation Breakdown](#animation-breakdown)
5. [Design Specifications](#design-specifications)
6. [Complete Code Implementation](#complete-code-implementation)
7. [Implementation Steps](#implementation-steps)

---

## Overview

This slot machine animation creates a casino-style reveal experience with three spinning reels that lock in sequence. The animation consists of:

- **Three spinning reels** displaying blurred "???" text
- **Staggered locking animation** (reels lock one after another)
- **Smooth transitions** from spinning → locked state
- **Reveal animation** that shows the actual values with blur-to-clear effect

### Key Features

- **Spinning State**: Reels show blurred "???" with vertical motion blur
- **Locking State**: Each reel locks with a scale animation and lock icon
- **Staggered Timing**: Reels lock with 50ms delays for visual polish
- **Reveal Animation**: Values appear with blur-to-clear transition

---

## Dependencies

### Required Packages

```json
{
  "framer-motion": "^12.23.24",  // Animation library
  "lucide-react": "^0.545.0",     // Lock icon
  "react": "^19.2.0"              // React framework
}
```

### Optional (for styling)

- **Tailwind CSS** (or any CSS-in-JS solution)
- **TypeScript** (for type safety)

---

## Component Architecture

The slot machine consists of two main components:

```
RevealAnimation (Parent)
├── Container with status text
└── Three SpinningReel components
    ├── SpinningReel #1 (ASSET)
    ├── SpinningReel #2 (LEVERAGE) 
    └── SpinningReel #3 (SIDE)
```

### Component Responsibilities

1. **RevealAnimation**: 
   - Manages the overall animation state
   - Coordinates when to trigger locking
   - Handles completion callback

2. **SpinningReel**: 
   - Individual reel with spinning animation
   - Handles lock transition
   - Manages its own locked state

---

## Animation Breakdown

### 1. Spinning Animation (Unlocking Phase)

**Purpose**: Create the illusion of a slot machine reel spinning rapidly.

**Visual Effects**:
- **Vertical Motion**: Text moves up and down (`y: [-50, 50]`)
- **Blur Effect**: `blur(2px)` creates motion blur
- **Opacity**: Reduced to 50% for spinning effect
- **Infinite Loop**: Repeats continuously until lock

**Animation Properties**:
```javascript
animate={{ y: [-50, 50] }}
transition={{ 
  repeat: Infinity, 
  duration: 0.1,      // Very fast (100ms per cycle)
  ease: "linear"      // Constant speed
}}
```

**Why it works**: The fast vertical motion combined with blur creates the perception of spinning content, even though it's just "???" text.

---

### 2. Locking Animation (Transition Phase)

**Purpose**: Smoothly transition from spinning to locked state.

**Sequence**:
1. **Exit Animation** (spinning state):
   - `opacity: 0` (fade out)
   - `scale: 0.5` (shrink)
   - Duration: `0.2s`

2. **Entry Animation** (locked state):
   - `scale: 1.5 → 1` (pop-in effect)
   - `opacity: 0 → 1` (fade in)
   - Shows lock icon + "LOCKED" text

3. **Staggered Timing**:
   - Reel 1: `delay: 0ms`
   - Reel 2: `delay: 50ms`
   - Reel 3: `delay: 100ms`

**Why staggered**: Creates a cascading effect that feels more polished and mechanical, like real slot machines.

---

### 3. Reveal Animation (Unlocking Phase)

**Purpose**: Show the actual value with a satisfying reveal.

**Animation Properties**:
```javascript
initial={{ 
  scale: 0.5, 
  opacity: 0, 
  filter: 'blur(10px)' 
}}
animate={{ 
  scale: 1, 
  opacity: 1, 
  filter: 'blur(0px)' 
}}
```

**Effect**: Value starts small, blurred, and invisible, then scales up while clearing the blur. Creates a "coming into focus" effect.

---

## Design Specifications

### Container Styling

```css
/* Main container */
.container {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  height: 256px;        /* h-64 */
  gap: 24px;            /* space-y-6 */
  max-width: 448px;     /* max-w-md */
  margin: 0 auto;
}

/* Reel grid */
.reel-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 12px;            /* gap-3 */
  width: 100%;
}
```

### Individual Reel Styling

```css
.reel-container {
  background: rgba(background, 0.5);  /* bg-card/50 */
  padding: 12px;                       /* p-3 */
  border-radius: 12px;                 /* rounded-xl */
  border: 1px solid border-color;      /* border border-border */
  height: 128px;                       /* h-32 */
  position: relative;
  overflow: hidden;
  backdrop-filter: blur(4px);           /* backdrop-blur-sm */
}

.reel-label {
  font-size: 10px;                     /* text-[10px] */
  text-transform: uppercase;
  letter-spacing: 0.1em;                /* tracking-wider */
  font-family: monospace;               /* font-mono */
  position: absolute;
  top: 8px;                            /* top-2 */
  z-index: 10;
}

.spinning-text {
  font-size: 36px;                     /* text-4xl */
  font-weight: 900;                    /* font-black */
  opacity: 0.5;
}
```

### Lock Icon Styling

```css
.lock-icon {
  width: 32px;                          /* w-8 */
  height: 32px;                         /* h-8 */
  color: muted-foreground/50;
  margin-bottom: 4px;                   /* mb-1 */
}

.locked-text {
  font-size: 12px;                     /* text-xs */
  font-family: monospace;              /* font-mono */
  color: muted-foreground;
}
```

---

## Complete Code Implementation

### TypeScript Interfaces

```typescript
interface RevealAnimationProps {
  onComplete: () => void;              // Callback when animation finishes
  positionReady?: boolean;             // Skip to lock immediately if true
}

interface SpinningReelProps {
  label: string;                       // Label shown at top (e.g., "ASSET")
  forcelock: boolean;                  // Trigger to start locking
  delay: number;                       // Stagger delay in milliseconds
  color?: string;                      // Text color class (optional)
}
```

### Complete RevealAnimation Component

```typescript
import { motion, AnimatePresence } from "framer-motion";
import { useState, useEffect, useRef } from "react";
import { Lock } from "lucide-react";

interface RevealAnimationProps {
  onComplete: () => void;
  positionReady?: boolean;
}

export function RevealAnimation({ 
  onComplete, 
  positionReady = false 
}: RevealAnimationProps) {
  const [isCompleting, setIsCompleting] = useState(false);
  const hasCompletedRef = useRef(false);

  /**
   * When positionReady becomes true, immediately trigger lock sequence
   * This allows skipping the spinning phase if data is already available
   */
  useEffect(() => {
    if (positionReady && !hasCompletedRef.current) {
      hasCompletedRef.current = true;
      setIsCompleting(true);

      // Small delay to show lock effect before calling completion callback
      setTimeout(() => {
        onComplete();
      }, 300);
    }
  }, [positionReady, onComplete]);

  return (
    <div className="flex flex-col items-center justify-center h-64 space-y-6 w-full max-w-md mx-auto">
      {/* Three spinning reels in a grid */}
      <div className="grid grid-cols-3 gap-3 w-full">
        <SpinningReel 
          label="ASSET" 
          forcelock={isCompleting} 
          delay={0} 
        />
        <SpinningReel 
          label="LEVERAGE" 
          forcelock={isCompleting} 
          delay={50} 
          color="text-accent" 
        />
        <SpinningReel 
          label="SIDE" 
          forcelock={isCompleting} 
          delay={100} 
        />
      </div>

      {/* Status text below reels */}
      <motion.div
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.3 }}
        className="text-center text-sm font-mono text-muted-foreground animate-pulse"
      >
        {isCompleting ? "POSITION LOCKED!" : "LOCKING POSITION..."}
      </motion.div>
    </div>
  );
}
```

### Complete SpinningReel Component

```typescript
function SpinningReel({ 
  label, 
  forcelock, 
  delay, 
  color = "text-foreground" 
}: SpinningReelProps) {
  const [isLocked, setIsLocked] = useState(false);

  /**
   * Lock mechanism: When forcelock becomes true, wait for delay,
   * then set isLocked to true. This creates staggered locking effect.
   */
  useEffect(() => {
    if (forcelock && !isLocked) {
      const timer = setTimeout(() => {
        setIsLocked(true);
      }, delay);
      
      return () => clearTimeout(timer);
    }
  }, [forcelock, delay, isLocked]);

  return (
    <div className="bg-card/50 p-3 rounded-xl border border-border text-center relative overflow-hidden h-32 flex flex-col items-center justify-center backdrop-blur-sm">
      {/* Label at top of reel */}
      <div className="text-[10px] text-muted-foreground uppercase tracking-wider font-mono absolute top-2 z-10">
        {label}
      </div>
      
      {/* Content area - switches between spinning and locked */}
      <div className="relative w-full h-full flex items-center justify-center">
        <AnimatePresence mode="wait">
          {!isLocked ? (
            /* SPINNING STATE */
            <motion.div
              key="spinning"
              initial={{ opacity: 0, filter: "blur(10px)" }}
              animate={{ opacity: 1, filter: "blur(2px)" }}
              exit={{ opacity: 0, scale: 0.5, transition: { duration: 0.2 } }}
              className="absolute inset-0 flex flex-col items-center justify-center"
            >
              {/* Spinning "???" text with vertical motion */}
              <motion.div 
                animate={{ y: [-50, 50] }}
                transition={{ 
                  repeat: Infinity, 
                  duration: 0.1, 
                  ease: "linear" 
                }}
                className={`font-black text-4xl opacity-50 ${color}`}
              >
                ???
              </motion.div>
            </motion.div>
          ) : (
            /* LOCKED STATE */
            <motion.div
              key="locked"
              initial={{ scale: 1.5, opacity: 0 }}
              animate={{ scale: 1, opacity: 1 }}
              className="flex flex-col items-center justify-center"
            >
              {/* Lock icon */}
              <Lock className="w-8 h-8 text-muted-foreground/50 mb-1" />
              
              {/* "LOCKED" text */}
              <div className="text-xs font-mono text-muted-foreground">
                LOCKED
              </div>
              
              {/* Subtle pulse overlay */}
              <div className="absolute inset-0 bg-foreground/5 animate-pulse" />
            </motion.div>
          )}
        </AnimatePresence>
      </div>
      
      {/* Mechanical shutter flash effect (optional) */}
      {isLocked && (
        <motion.div 
          initial={{ height: "0%" }}
          animate={{ height: "0%" }}
          className="absolute inset-0 bg-white/20 z-20"
        />
      )}
    </div>
  );
}
```

### Complete MysteryBox Component (Reveal Animation)

The `MysteryBox` component is used after locking to reveal the actual values. It shows a locked state initially, then reveals the value with a blur-to-clear animation.

```typescript
import { motion, AnimatePresence } from "framer-motion";
import { Lock } from "lucide-react";

interface MysteryBoxProps {
  label: string;        // Label shown at top (e.g., "ASSET")
  value: string;        // Value to reveal (e.g., "BTC" or "100x")
  isRevealed: boolean;  // When true, shows value; when false, shows lock
  color?: string;       // Text color class (optional)
}

function MysteryBox({ 
  label, 
  value, 
  isRevealed, 
  color = "text-foreground" 
}: MysteryBoxProps) {
  return (
    <div className="bg-card/50 backdrop-blur-md border border-border rounded-xl p-2 h-24 flex flex-col items-center justify-center relative overflow-hidden">
      {/* Label at top */}
      <div className="text-[10px] text-muted-foreground uppercase tracking-wider font-mono absolute top-2">
        {label}
      </div>

      {/* Content switches between locked and revealed */}
      <AnimatePresence mode="wait">
        {isRevealed ? (
          /* REVEALED STATE - Shows actual value */
          <motion.div
            key="revealed"
            initial={{ 
              scale: 0.5, 
              opacity: 0, 
              filter: 'blur(10px)' 
            }}
            animate={{ 
              scale: 1, 
              opacity: 1, 
              filter: 'blur(0px)' 
            }}
            className={`font-black text-xl ${color}`}
          >
            {value}
          </motion.div>
        ) : (
          /* HIDDEN STATE - Shows lock icon */
          <motion.div
            key="hidden"
            exit={{ opacity: 0, scale: 0.5 }}
            className="flex flex-col items-center justify-center"
          >
            <Lock className="w-6 h-6 text-muted-foreground/30" />
            <div className="text-[10px] text-muted-foreground/30 mt-1">
              ???
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
```

**Usage Example**:

```typescript
// Reveal sequence with staggered timing
const [revealStage, setRevealStage] = useState(0); // 0: Hidden, 1: Asset, 2: Leverage, 3: Side

// Trigger reveals sequentially
setTimeout(() => setRevealStage(1), 1000);  // Reveal asset after 1s
setTimeout(() => setRevealStage(2), 2000);  // Reveal leverage after 2s
setTimeout(() => setRevealStage(3), 3000);  // Reveal side after 3s

// In JSX
<div className="grid grid-cols-3 gap-3">
  <MysteryBox
    label="ASSET"
    value="BTC"
    isRevealed={revealStage >= 1}
  />
  <MysteryBox
    label="LEVERAGE"
    value="100x"
    isRevealed={revealStage >= 2}
    color="text-accent"
  />
  <MysteryBox
    label="SIDE"
    value="LONG"
    isRevealed={revealStage >= 3}
    color="text-emerald-500"
  />
</div>
```

**Key Differences from SpinningReel**:
- **No spinning animation** - just locked vs revealed states
- **Shows actual values** instead of "???"
- **Used after locking** to reveal what was locked
- **Smaller size** (h-24 vs h-32) for compact display

---

## Implementation Steps

### Step 1: Install Dependencies

```bash
npm install framer-motion lucide-react
# or
yarn add framer-motion lucide-react
```

### Step 2: Create the Components

1. Create `RevealAnimation.tsx` with the parent component
2. Create `SpinningReel` as a nested component (or separate file)

### Step 3: Set Up State Management

The component uses React hooks:
- `useState` for local state (`isCompleting`, `isLocked`)
- `useRef` to prevent duplicate completion calls
- `useEffect` to handle lock triggers

### Step 4: Configure Animations

**Framer Motion Setup**:
- `AnimatePresence` with `mode="wait"` ensures smooth transitions
- Each animation state has unique `key` prop
- Exit animations run before entry animations

### Step 5: Styling

Apply your styling system:
- **Tailwind CSS**: Use the provided classes
- **CSS Modules**: Convert classes to module classes
- **Styled Components**: Convert to styled-components syntax
- **Plain CSS**: Use the CSS specifications above

### Step 6: Integration

```typescript
// In your parent component
import { RevealAnimation } from './components/RevealAnimation';

function MyComponent() {
  const [showReveal, setShowReveal] = useState(true);
  const [positionReady, setPositionReady] = useState(false);

  const handleComplete = () => {
    // Transition to next screen/state
    setShowReveal(false);
  };

  return (
    <>
      {showReveal && (
        <RevealAnimation 
          onComplete={handleComplete}
          positionReady={positionReady}
        />
      )}
    </>
  );
}
```

---

## Animation Timing Breakdown

### Complete Animation Sequence

```
Time    | Action
--------|----------------------------------
0ms     | Animation starts, reels spinning
...     | Reels continue spinning
300ms   | Status text fades in
...     | (Wait for positionReady or manual trigger)
T+0ms   | Reel 1 starts locking (delay: 0ms)
T+50ms  | Reel 2 starts locking (delay: 50ms)
T+100ms | Reel 3 starts locking (delay: 100ms)
T+300ms | onComplete callback fires
```

### Lock Transition Timing

```
Reel Lock Sequence:
├─ Exit animation: 200ms (spinning → exit)
├─ Delay: 0-100ms (stagger)
└─ Entry animation: ~300ms (locked → visible)
```

---

## Customization Options

### Adjust Animation Speed

```typescript
// Faster spinning
transition={{ repeat: Infinity, duration: 0.05, ease: "linear" }}

// Slower spinning
transition={{ repeat: Infinity, duration: 0.2, ease: "linear" }}
```

### Change Stagger Timing

```typescript
// More dramatic stagger
<SpinningReel delay={0} />
<SpinningReel delay={100} />
<SpinningReel delay={200} />

// Simultaneous lock
<SpinningReel delay={0} />
<SpinningReel delay={0} />
<SpinningReel delay={0} />
```

### Modify Blur Intensity

```typescript
// More blur (more mysterious)
animate={{ opacity: 1, filter: "blur(4px)" }}

// Less blur (more readable)
animate={{ opacity: 1, filter: "blur(1px)" }}
```

### Change Reel Count

```typescript
// Two reels
<div className="grid grid-cols-2 gap-3">
  <SpinningReel label="ASSET" forcelock={isCompleting} delay={0} />
  <SpinningReel label="SIDE" forcelock={isCompleting} delay={50} />
</div>

// Four reels
<div className="grid grid-cols-4 gap-3">
  {/* ... four SpinningReel components */}
</div>
```

---

## Troubleshooting

### Reels Not Spinning

- Check that `forcelock` is `false` initially
- Verify `AnimatePresence` is wrapping the content
- Ensure `key` props are unique ("spinning" vs "locked")

### Lock Animation Not Triggering

- Verify `forcelock` prop changes to `true`
- Check `delay` values are reasonable (0-200ms)
- Ensure `isLocked` state is updating (add console.log)

### Stagger Not Working

- Verify each reel has different `delay` values
- Check that `forcelock` changes simultaneously for all reels
- Ensure timers aren't being cleared prematurely

### Performance Issues

- Reduce blur intensity if laggy
- Lower animation duration for faster devices
- Consider using `will-change: transform` CSS property

---

## Alternative Implementations

### Without Framer Motion

If you can't use Framer Motion, use CSS animations:

```css
@keyframes spin {
  0%, 100% { transform: translateY(-50px); }
  50% { transform: translateY(50px); }
}

.spinning {
  animation: spin 0.1s linear infinite;
  filter: blur(2px);
  opacity: 0.5;
}

.locked {
  animation: lockIn 0.3s ease-out;
}

@keyframes lockIn {
  0% { transform: scale(1.5); opacity: 0; }
  100% { transform: scale(1); opacity: 1; }
}
```

### With React Spring

```typescript
import { useSpring, animated } from '@react-spring/web';

const spin = useSpring({
  from: { y: -50 },
  to: { y: 50 },
  loop: true,
  config: { duration: 100 }
});

<animated.div style={spin}>???</animated.div>
```

---

## Summary

This slot machine animation creates an engaging reveal experience through:

1. **Spinning Phase**: Fast vertical motion with blur creates spinning illusion
2. **Locking Phase**: Staggered scale animations create mechanical feel
3. **Reveal Phase**: Blur-to-clear transition shows values satisfyingly

The key to success is:
- **Staggered timing** for polish
- **Smooth transitions** between states
- **Visual feedback** (blur, scale, opacity)
- **Proper state management** to prevent glitches

Use this guide to recreate the animation in any framework or styling system!
