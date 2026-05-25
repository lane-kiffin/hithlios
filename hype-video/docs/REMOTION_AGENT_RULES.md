# Remotion Agent Rules

Follow these rules when generating Remotion code:

## Core Primitives
- Use `useCurrentFrame()` to get current frame number
- Use `useVideoConfig()` to get fps, width, height, durationInFrames
- Use `interpolate()` for linear animations between values
- Use `spring()` for physics-based animations (prefer high damping for no bounce)

## Project Structure
- Keep each "shot" as a separate component in `src/scenes/`
- Put all assets in `public/` and load via `staticFile()`
- Register all compositions in `src/Root.tsx`
- Use `Sequence` to stitch shots together in time

## Styling
- Prefer CSS/Tailwind for layout over canvas
- Use `AbsoluteFill` for full-frame backgrounds
- No canvas hacks unless absolutely needed

## Animation Best Practices
- Spring config for smooth entrances: `{ damping: 200, stiffness: 100 }` (no bounce)
- Spring config for bouncy: `{ damping: 10, stiffness: 100 }`
- Use `extrapolateLeft: "clamp"` and `extrapolateRight: "clamp"` to prevent overshoot
- For 3D transforms, set `perspective` on parent and `transform` on child

## Assets
- Load images with `<Img src={staticFile("filename.png")} />`
- Load videos with `<Video src={staticFile("video.mp4")} />`
- Load audio with `<Audio src={staticFile("audio.mp3")} />`

## Common Patterns
```tsx
// Fade in
const opacity = interpolate(frame, [0, 30], [0, 1], { extrapolateRight: "clamp" });

// Scale entrance with spring
const scale = spring({ frame, fps, config: { damping: 200, stiffness: 100 } });

// Slide up entrance
const translateY = interpolate(spring({ frame, fps }), [0, 1], [100, 0]);

// Typewriter effect
const visibleChars = Math.floor(interpolate(frame, [0, duration], [0, text.length]));
const displayText = text.slice(0, visibleChars);
```
