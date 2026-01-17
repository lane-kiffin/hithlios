# High-Leverage Trade Progression UI  
## After Effects Animation Reference (Frame-by-Frame)

This document describes a sequence of UI state images representing a **single high-leverage trade lifecycle**.  
Each image corresponds to a **distinct animation beat** and should be treated as a **keyframe state** in After Effects.

Use these descriptions to:
- Rebuild layers in After Effects
- Drive JSX-based animations via Cursor
- Control timing, easing, particles, counters, and emphasis effects

---

## 01 — Trade Start / Idle State  
**File:** `iPhone 16 Pro -.png`

### Visual State (from Figma)
- Dark green gradient card with soft glow
- **● WINNING** status (green dot, top-left)
- **LIVE** pill badge with timer **⊙ 45.3s** (top-right)
- Main PnL text: **+$0.00** (large, centered, white)
- Flat horizontal dotted chart line
- **ENTRY** label with pulsing green dot on left
- Balance: **$4,872.50** with $ icon (bottom-left)
- Position: **$50.00** with chart icon, delta **+$0.00** (bottom-right)

### Animation Intent
- Fade in card container (opacity 0 → 100)
- Subtle background glow pulse
- Timer countdown animation (45.3s → decreasing)
- PnL counter idle (no movement)
- Chart grid visible but inactive
- Entry dot pulsing

---

## 02 — Initial Movement  
**File:** `iPhone 16 Pro --1.png`

### Visual State
- PnL still reads **+$0.00**
- Chart line begins slight upward slope
- Entry dot remains anchored left
- No percentage indicator yet

### Animation Intent
- Animate chart line draw (left → right)
- Ease: `easeOutQuad`
- Entry dot emits faint pulse
- Subtle anticipation before gain reveal

---

## 03 — First Gain (+25%)  
**File:** `iPhone 16 Pro --2.png`

### Visual State
- PnL updates to **+$31.87**
- Green **↑ 25%** label appears under PnL
- Chart line now visibly sloped upward
- Right-side endpoint dot glowing

### Animation Intent
- Number count-up: 0 → 31.87
- Percentage text fade + slide up
- Endpoint dot scale pop (1 → 1.2 → 1)
- Slight camera zoom-in (2–3%)

---

## 04 — 25% Celebration Burst  
**File:** `iPhone 16 Pro --3.png`

### Visual State (from Figma)
- Large **+25%** text in yellow/gold
- **⭐ Shooting star** emoji above percentage
- Multi-color confetti particles (green, yellow, cyan, orange, pink dots)
- Trade card visible behind effects with **+$31.87**

### Animation Intent
- Confetti emitter burst (short-lived)
- ⭐ emoji pop-in with slight bounce
- +25% text scale overshoot (slam effect)
- Sound-sync friendly moment

---

## 05 — Mid Gain (+50%)  
**File:** `iPhone 16 Pro --4.png`

### Visual State
- PnL updates to **+$63.75**
- Green **↑ 50%** indicator
- Chart line continues steady climb
- Position delta updates (+$13.75)

### Animation Intent
- Counter animation from previous value
- Chart line redraws slightly higher
- Glow intensity increases subtly
- Maintain momentum, no celebration yet

---

## 06 — 50% Celebration (🔥)  
**File:** `iPhone 16 Pro --5.png`

### Visual State (from Figma)
- Large **+50%** text in yellow/gold
- **🔥 Fire** emoji above percentage
- Dense multi-color confetti particles
- Trade card visible behind with **+$63.75** and position delta **+$13.75**

### Animation Intent
- 🔥 emoji pop-in with bounce
- +50% text scale overshoot
- Confetti heavier density than 25% burst
- Slight screen shake (very subtle)
- Emphasize acceleration

---

## 07 — High Gain (+75%)  
**File:** `iPhone 16 Pro --6.png`

### Visual State
- PnL reads **+$95.63**
- Green **↑ 75%**
- Chart approaching upper bound
- Endpoint dot brighter, more glow

### Animation Intent
- Faster number count-up
- Endpoint dot trailing glow
- Background gradient slightly brighter
- Tension build before final push

---

## 08 — Rebuy / Add Position  
**File:** `iPhone 16 Pro --7.png`

### Visual State (from Figma)
- Trade card visible with **+$95.63** @ **75%**
- **Green circular pulse** expanding behind overlay
- **BUYING** text in white (centered, all caps)
- **+$50.00** in bright green below BUYING
- Position delta shows **+$45.63**

### Animation Intent
- Green circular pulse expand + fade (rings outward)
- BUYING text scale-in with pop
- +$50.00 text fade in slightly after
- Suggest compounding / doubling down
- Short, punchy beat (~0.8s)

---

## 09 — Max Gain (+100%)  
**File:** `iPhone 16 Pro --8.png`

### Visual State
- PnL reads **+$127.50**
- Green **↑ 100%**
- Chart at peak
- Very clean, no effects yet

### Animation Intent
- Final count-up with slow ease-out
- Chart line locks into final position
- Hold for anticipation (½–1s)

---

## 10 — 2× Win Celebration  
**File:** `iPhone 16 Pro --9.png`

### Visual State (from Figma)
- **💰 Money bag** emoji above text
- Bold **2X!** text in yellow/gold below emoji
- Maximum confetti burst (largest density)
- Trade card visible behind with **+$127.50** @ **100%**
- Peak emotional payoff

### Animation Intent
- 💰 emoji pop-in first with bounce
- 2X! text slam-in with overshoot
- Confetti full-screen maximum density
- Strong end beat for social clip

---

## 11 — Reset / Loop Back  
**File:** `iPhone 16 Pro --0.png` *(same as start state)*

### Visual State
- PnL resets to **+$0.00**
- Flat chart
- Entry dot reset
- Ready for next spin/trade

### Animation Intent
- Hard cut or flash transition
- Or reverse animation for loop
- Designed for seamless looping video

---

## Global Animation Notes

- **Aspect ratio:** Vertical (mobile-first)
- **Easing:** Favor `easeOutExpo`, `easeOutBack`
- **Color language:**
  - Green = profit
  - Yellow = milestone
- **Confetti:** Lightweight circles, soft blur
- **Typography:** Large numeric emphasis, minimal labels
- **Overall vibe:**  
  _Slot machine × trading terminal × dopamine_

---

## Intended JSX Use

This document is designed to be read by Cursor to:
- Generate AE layer structures
- Animate numeric counters
- Spawn particle systems
- Control timing & sequencing
- Build a reusable trade animation template

---

# JSX Scripts Reference

## Available Scripts

### 1. `SlotMachineAnimation.jsx` — Polymarket-Style Slot Selector
Creates the ASSET / LEVERAGE / SIDE selector with casino-style reveal.

**Features:**
- Focus snapping (blur → sharp in 12 frames)
- Soft bloom + glow on each slot
- Camera push on each lock
- Magnetic easing (overshoot, then settle)
- Shimmer/scanline sweep during spin
- Sequential lock reveals (BTC → 50x → LONG)

**States:**
- SM-01: Idle (???)
- SM-02: Spinning (shimmer + blur)
- SM-03: Asset Locked (BTC, red glow)
- SM-04: Leverage Locked (50x, gold glow)
- SM-05: Fully Revealed (LONG, blue glow)

**Timeline:**
```
0.0s  → Idle (establish)
0.5s  → Spin starts (tension build)
1.5s  → ASSET locks (BTC)
1.9s  → LEVERAGE locks (50x)
2.3s  → SIDE locks (LONG)
2.9s  → Fully revealed (hold for comprehension)
```

**Customization:**
```javascript
// Change the locked values
SLOT_CONFIG.content = {
  asset: { label: "ASSET", values: ["BTC", "ETH", "SOL"], final: "ETH" },
  leverage: { label: "LEVERAGE", values: ["10x", "25x", "50x", "100x"], final: "100x" },
  side: { label: "SIDE", values: ["LONG", "SHORT"], final: "SHORT" }
};
```

**Usage:**
```
File > Scripts > Run Script File... > SlotMachineAnimation.jsx
```

Creates precomp: `PRE_SlotMachine` — drop into main hype video as intro sequence.

---

### 2. `HitOneHypeVideo.jsx` — Main Composition Builder
The primary script that generates a complete 15-second trade lifecycle composition.

**Features:**
- Creates full composition with gradient background
- Builds glassmorphism trade card
- Animated P&L counter with currency formatting
- Dynamic chart line that follows gains
- Confetti bursts at 25%, 50%, 100%
- Celebration text slams
- 2X win celebration with 💰 emoji
- Slider intro animation
- Close button with dynamic values
- Audio sync markers

**Usage:**
```
File > Scripts > Run Script File... > HitOneHypeVideo.jsx
```

---

### 3. `ImportFigmaAssets.jsx` — Asset Organization
Imports and organizes your Figma-exported PNGs into AE project.

**Expected Files:**

*Trade Screens:*
- `iPhone 16 Pro -.png` through `iPhone 16 Pro --9.png`

*UI Components:*
- `Container.png`, `Container-1.png`, `Container-2.png`
- `Slider Low.png`, `Slider High.png`
- `HitButton.png`, `HitButton-1.png`

*Slot Machine States:*
- `1.1_ SLOT MACHINE - IDLE STATE.png`
- `1.2_ SLOT MACHINE- SPINNING STATE (with shimmer).png`
- `1.3_ SLOT MACHINE- ASSET LOCKED (First Reveal).png`
- `1.4_ SLOT MACHINE - LEVERAGE LOCKED (Second Reveal).png`
- `1.5_ SLOT MACHINE - FULLY REVEALED (All Locked).png`

**Creates:**
- `HIT_ONE_Screen_Sequence` comp (trade lifecycle)
- `HIT_ONE_UI_Components` comp (UI showcase)
- `PRE_SlotMachine_FromAssets` comp (slot machine with crossfades)
- Organized folder structure in Project panel

**Usage:**
```
File > Scripts > Run Script File... > ImportFigmaAssets.jsx
Select folder containing Figma exports when prompted
```

---

### 4. `CelebrationEffects.jsx` — Reusable Celebrations
Modular celebration effects you can trigger at any time.

**Functions Available:**
```javascript
$.global.HitOneCelebrations.createConfettiBurst(comp, {
  triggerTime: 3.5,
  position: [540, 640],
  density: "high",  // "low", "normal", "high", "max"
  colors: [[1, 0.85, 0.2], [0.2, 0.9, 0.4]]
});

$.global.HitOneCelebrations.createMilestoneSlam(comp, {
  text: "+50%",
  triggerTime: 5.0,
  style: "bounce"  // "slam", "bounce", "scale"
});

$.global.HitOneCelebrations.createEmojiPop(comp, {
  emoji: "🔥",
  triggerTime: 5.1,
  style: "pop"  // "pop", "spin", "bounce"
});

$.global.HitOneCelebrations.createScreenShake(comp, {
  triggerTime: 5.0,
  intensity: "normal"  // "subtle", "normal", "heavy"
});

// Presets (full celebrations)
$.global.HitOneCelebrations.presets.celebrate25(comp, 3.5);
$.global.HitOneCelebrations.presets.celebrate50(comp, 5.0);
$.global.HitOneCelebrations.presets.celebrate2X(comp, 12.0);
```

---

### 5. `PolymarketStyleBuilder.jsx` — Global Look + UI Components
Creates the signature Polymarket visual style and component animations.

**Global Look Creates:**
- Dark navy gradient background
- Vignette adjustment layer
- Bloom/glow effect (threshold 60, radius 70)
- Subtle animated grain (2-3%)
- Motion blur enabled (shutter 220°)

**Animation Functions:**
```javascript
// Overshoot pop (92% → 105% → 100%)
polymarketPop(layer, triggerTime, baseScale);

// Focus snap (blur 14 → 0 with fade)
polymarketFocusIn(comp, targetLayer, triggerTime);

// Subtle drift (keeps elements "alive")
polymarketDrift(layer, seed);
```

**Component Builders:**
```javascript
// Close button (idle, closing, confirmed states)
buildCloseButton(comp, {
  state: "idle",  // or "closing", "confirmed"
  tIn: 0.2,
  tOut: 1.5,
  pos: [540, 1320]
});

// Action buttons with press animation
buildHitButton(comp, {
  variant: "green",  // or "red"
  tIn: 0.5,
  tOut: 1.0,
  pressAt: 0.8,      // optional tap moment
  pos: [540, 1520]
});
```

**Usage:**
```
1. Select your composition
2. File > Scripts > Run Script File... > PolymarketStyleBuilder.jsx
```

---

### 6. `TradingAnimations.jsx` — Trading UI Components
Expression-driven trading UI elements.

**Number Counters:**
```javascript
$.global.HitOneTrading.counters.createPnL(comp, {
  beats: [
    { time: 0, value: 0 },
    { time: 3.5, value: 31.87 },
    { time: 6.5, value: 63.75 }
  ]
});

$.global.HitOneTrading.counters.createPercent(comp, {
  baseAmount: 50,
  pnlLayerName: "PnL_Counter"
});
```

**Charts:**
```javascript
$.global.HitOneTrading.charts.createChart(comp, {
  pnlLayerName: "PnL_Counter",
  maxPnl: 127.5
});
```

**Controls:**
```javascript
$.global.HitOneTrading.controls.createSlider(comp, {
  animations: [
    { time: 0, value: 1 },
    { time: 0.8, value: 500 },
    { time: 1.5, value: 50 }
  ]
});

$.global.HitOneTrading.controls.createCloseButton(comp, {
  pnlLayerName: "PnL_Counter",
  showAt: 8
});
```

---

## Recommended Workflow

1. **Import Assets First**
   Run `ImportFigmaAssets.jsx` to bring in your Figma exports

2. **Create Slot Machine Intro**
   Run `SlotMachineAnimation.jsx` to generate the selector reveal
   (Creates `PRE_SlotMachine` precomp)

3. **Generate Trade Animation**
   Run `HitOneHypeVideo.jsx` to create the trade lifecycle

4. **Combine Into Master Comp**
   Create master comp and place:
   - `PRE_SlotMachine` at 0s (intro)
   - `HIT_ONE_Hype_Video` at 3.5s (after slot reveal)

5. **Customize Celebrations**
   Use `CelebrationEffects.jsx` functions to add/modify bursts

6. **Fine-tune Trading UI**
   Use `TradingAnimations.jsx` to adjust counters, charts, timing

7. **Replace Shape Layers (Optional)**
   Swap generated layers with imported Figma assets for exact match

8. **Add Music & Sound FX**
   Use the markers in timeline for audio sync:
   - SPIN_START → whoosh/slot machine sound
   - LOCK_ASSET, LOCK_LEVERAGE, LOCK_SIDE → snap/lock sounds
   - Celebration markers → confetti/coin sounds

---

## Timing Configuration

### Trade Lifecycle Beats
Edit `CONFIG.beats` in `HitOneHypeVideo.jsx` to change progression:

```javascript
beats: [
  { time: 0.5,  pnl: 0,      percent: 0,   celebration: null },
  { time: 2.0,  pnl: 0,      percent: 0,   celebration: null },
  { time: 3.5,  pnl: 31.87,  percent: 25,  celebration: "25%" },
  // ... customize as needed
]
```

### Slot Machine Timing
Edit `SLOT_CONFIG.timing` in `SlotMachineAnimation.jsx`:

```javascript
timing: {
  idle: 0.5,           // Initial ??? state
  spinStart: 0.5,      // When slots start spinning
  spinDuration: 1.0,   // How long the spin lasts
  lock1_asset: 1.5,    // When ASSET locks
  lock2_leverage: 1.9, // When LEVERAGE locks
  lock3_side: 2.3,     // When SIDE locks
  holdReveal: 0.6      // Hold on final reveal
}
```

### Slot Machine Values
Customize what gets revealed:

```javascript
content: {
  asset: { 
    label: "ASSET", 
    values: ["BTC", "ETH", "SOL", "DOGE"], // Cycle options
    final: "BTC"  // Final locked value
  },
  leverage: { 
    label: "LEVERAGE", 
    values: ["10x", "25x", "50x", "100x"], 
    final: "50x" 
  },
  side: { 
    label: "SIDE", 
    values: ["LONG", "SHORT"], 
    final: "LONG" 
  }
}
```

---

# Supplemental UI Components  
## Trade Execution, Controls & Feedback (After Effects Reference)

These assets represent **interactive controls and terminal states** that sit around the core trade lifecycle.  
They should be animated as **micro-interactions** and **state transitions**, not static screens.

---

## 12 — Close Trade (Idle)  
**File:** `Container.png`

### Visual State
- Text: **✕ CLOSE FOR +$127.50**
- Subtext: *(return $177.50)*
- Minimal, compact horizontal pill
- Green profit emphasis
- Appears actionable (tap target)

### Animation Intent
- Fade + slight slide up into view
- Hover / focus glow pulse
- Profit number subtly shimmering
- Used as *pre-confirmation* CTA

---

## 13 — Closing State (In Progress)  
**File:** `Container-2.png`

### Visual State
- Text: **CLOSING…**
- Circular spinner icon to the left
- Button disabled / locked
- Darkened background, neutral tone

### Animation Intent
- Spinner rotation (linear, infinite)
- Button glow suppressed
- Cursor / tap disabled state
- Creates tension + suspense pause

---

## 14 — Close Trade (Confirmed)  
**File:** `Container-1.png`

### Visual State
- Same layout as Close Idle
- Confirms **✕ CLOSE FOR +$127.50**
- Reinforces final return amount
- Visually identical but contextually “done”

### Animation Intent
- Quick confirmation flash
- Green highlight sweep across text
- Optional haptic/sound sync moment
- Transitions immediately to balance update

---

## 15 — Bet Amount Slider (Low)  
**File:** `Slider Low.png`

### Visual State
- Balance: **$5,000**
- Bet Amount: **$1**
- Slider knob far left
- Clean white track on dark background

### Animation Intent
- Knob drag animation (elastic)
- Bet amount number scrubs smoothly
- Low-risk visual language
- Often shown before spin / entry

---

## 16 — Bet Amount Slider (High)  
**File:** `Slider High.png`

### Visual State
- Balance: **$5,000**
- Bet Amount: **$500**
- Slider knob far right
- Same track, higher tension

### Animation Intent
- Fast knob glide left → right
- Number accelerates while scrubbing
- Slight glow as value increases
- Communicates “max risk” instantly

---

## 17 — Risk Decrease Button  
**File:** `HitButton-1.png`

### Visual State
- Red pill button
- Label: **− 50%**
- Soft glow, rounded edges
- Negative / reduce exposure action

### Animation Intent
- Press-in scale (1 → 0.95)
- Red glow pulse on tap
- Immediate numeric adjustment elsewhere
- Feels defensive / corrective

---

## 18 — Add to Position Button  
**File:** `HitButton.png`

### Visual State
- Bright green pill
- Label: **+ $50.00**
- Strong glow, positive action
- Encourages compounding

### Animation Intent
- Bounce-in on appearance
- Press feedback with glow burst
- Triggers BUYING overlay (see Section 08)
- Key dopamine interaction

---

## Interaction Hierarchy Notes

- **Green buttons** = action, growth, aggression
- **Red buttons** = control, risk management
- **Sliders** = tension builders
- **Close actions** = resolution & payoff

---

## JSX / After Effects Implementation Notes

- Buttons should be **shape layers**, not raster
- Text counters must be **expression-driven**
- Sliders animate via position keyframes
- Spinner = shape layer + rotation expression
- All interactions designed to be:
  - Reusable
  - Parameterized
  - Composable into sequences

---

## Narrative Placement

Typical flow:
1. Slider adjusts bet
2. Green add button reinforces risk
3. Trade lifecycle plays
4. Close button appears
5. Closing spinner
6. Confirmation
7. Loop or reset

These components are **modular** and can be rearranged per edit.

---

# Slot Machine (Asset / Leverage / Side) — Spin + Reveal Sequence  
## Polymarket-Style "Focus Snap" + "Lock In" System

These images represent the **slot-machine selector** that determines:
- **ASSET**
- **LEVERAGE**
- **SIDE (Long/Short)**

Treat each image as a **keyframe state**. The "Polymarket feel" comes from:
- **Focus snapping** (blur → sharp)
- **Soft bloom + glow**
- **Subtle camera push** on each lock
- **Magnetic easing** (overshoot, then settle)
- **Shimmer / scanline pass** during spin state

---

## SM-01 — Idle State  
**File:** `1.1_ SLOT MACHINE - IDLE STATE.png`

### Visual State (from Figma)
- 3-slot UI centered on dark navy blue field (#1a1f2e)
- Headers: **ASSET / LEVERAGE / SIDE** (small caps, gray #6b7280)
- Each slot shows **???** in white text
- Rounded rectangle tiles with dark background (#252a3a)
- Subtle shadow + soft bloom around slots
- No lock icons visible yet

### Animation Intent
- Fade in + micro scale (98 → 100)
- Ambient drift (1–3px)
- Very subtle glow breathing (slow pulse)
- Sets "mystery" tone before spin

---

## SM-02 — Spinning State (Shimmer)  
**File:** `1.2_ SLOT MACHINE- SPINNING STATE (with shimmer).png`

### Visual State (from Figma)
- Slots appear "active" with visible cycling values
- ASSET cycles: **ETH / SOL / DOGE** (vertically stacked, blurred edges)
- LEVERAGE cycles: **25x / 40x / 10x** (vertically stacked)
- SIDE cycles: **SHORT / LONG / ???** (vertically stacked)
- Values have motion blur effect (top/bottom fade)
- Shimmer/light sweep across slots
- Background remains dark navy blue

### Animation Intent
- Slot content cycles vertically (real scroll with multiple values visible)
- Add shimmer pass (diagonal or horizontal light sweep)
- Increase bloom slightly while spinning
- Optional subtle "machine vibration" (tiny position jitter 1–2px)
- This is the main "spin" beat (usually 0.4–1.2s)

---

## SM-03 — First Reveal (ASSET Locked)  
**File:** `1.3_ SLOT MACHINE- ASSET LOCKED (First Reveal).png`

### Visual State (from Figma)
- **ASSET** label turns red/coral color
- **🔒 Lock icon** appears above ASSET
- **ASSET slot locks** to: **BTC** (large, white text)
- ASSET tile has **warm red/orange glow** border
- LEVERAGE still cycling: **20x / 30x / 15x** visible
- SIDE still cycling: **LONG / ??? / SHORT** visible
- Other two labels remain gray

### Animation Intent
- ASSET slot does a **focus snap**: blur → sharp in ~10–14 frames
- ASSET tile does a **pop** (92% → 105% → 100%)
- 🔒 lock icon fades in above ASSET label
- ASSET label color change: gray → red
- Add quick highlight sweep across ASSET tile
- Subtle camera push-in (2–3%)
- LEVERAGE and SIDE continue spinning

---

## SM-04 — Second Reveal (LEVERAGE Locked)  
**File:** `1.4_ SLOT MACHINE - LEVERAGE LOCKED (Second Reveal).png`

### Visual State (from Figma)
- **ASSET** remains locked: **BTC** (red glow, 🔒 icon)
- **LEVERAGE** label turns gold/yellow color
- **🔒 Lock icon** appears above LEVERAGE
- **LEVERAGE locks** to: **50x** (large, white text)
- LEVERAGE tile has **gold/yellow glow** border
- SIDE still cycling: **SHORT / LONG / ???** visible
- SIDE label remains gray

### Animation Intent
- LEVERAGE gets the same **focus snap** + **pop**
- 🔒 lock icon fades in above LEVERAGE label
- LEVERAGE label color change: gray → gold
- Slightly stronger bloom on this beat (rising excitement)
- Add a tiny "tick" / notch feel (1–2 frame overshoot + settle)
- SIDE continues to scroll

---

## SM-05 — Fully Revealed (All Locked)  
**File:** `1.5_ SLOT MACHINE - FULLY REVEALED (All Locked).png`

### Visual State (from Figma)
- All three labels are colored with 🔒 icons:
  - **ASSET**: red/coral label, **BTC**, red glow border
  - **LEVERAGE**: gold/yellow label, **50x**, gold glow border
  - **SIDE**: cyan/blue label, **LONG**, blue glow border
- All three tiles have matching colored outer glow
- Clean, readable, highest clarity state
- Black/dark background with three glowing tiles
- Strong "completed" / "jackpot" vibe

### Animation Intent
- SIDE does final **focus snap** + **pop**
- 🔒 lock icon fades in above SIDE label
- SIDE label color change: gray → cyan/blue
- Add a **final glow swell** across all three tiles
- Optional: "confirmation" shimmer sweep across entire unit
- Hold 0.3–0.8s for comprehension before trade card transition

---

## Slot Machine Timing Recipe (Polymarket Cadence)

A good default pacing:
1. **Idle**: 0.3–0.6s (establish)
2. **Spin**: 0.6–1.2s (tension)
3. **Lock 1 (Asset)**: ~0.25s beat
4. **Lock 2 (Leverage)**: ~0.25s beat
5. **Lock 3 (Side)**: ~0.25s beat
6. **Hold Fully Revealed**: 0.4–0.8s (readability)
7. Transition into the main trade UI (card appears / zooms in)

---

## Slot Machine Implementation Notes (AE / JSX)

- Build as a **precomp** named: `PRE_SlotMachine`
- Inside precomp, treat each state as:
  - A single PNG crossfade, OR
  - Rebuilt vector layers for real slot scrolling
- Recommended effects stack:
  - Glow (0.6–1.0 intensity)
  - Subtle Noise/Grain (2–4%)
  - Motion Blur ON (shutter ~200–240)
- Each lock beat uses:
  - opacity 0→100 (6–10 frames)
  - y slide +12 to +24px
  - scale 92→105→100
  - blur 14→0 (focus snap)

---

