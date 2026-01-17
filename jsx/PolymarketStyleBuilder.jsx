/*
 * POLYMARKET STYLE UI BUILDER - After Effects JSX Script
 * ======================================================
 * Creates the global "Polymarket" look:
 * - Gradient background with dark navy base
 * - Vignette overlay
 * - Bloom/glow adjustment
 * - Subtle grain
 * - Motion blur enabled
 * 
 * Animation Primitives:
 * - polymarketPop() — overshoot scale animation
 * - polymarketFocusIn() — blur → sharp focus snap
 * - polymarketDrift() — subtle "alive" position drift
 * 
 * Component Builders:
 * - buildCloseButton() — idle, closing, confirmed states
 * - buildHitButton() — green/red action buttons with press feel
 *
 * REQUIRED imported footage names:
 *  - "Container.png"      (Close Idle)
 *  - "Container-1.png"    (Close Confirmed)
 *  - "Container-2.png"    (Closing...)
 *  - "HitButton.png"      (Green +$50.00)
 *  - "HitButton-1.png"    (Red -50%)
 * 
 * Usage: Select a composition, then run this script
 */

(function PolymarketUI() {
  // -----------------------------
  // Helpers
  // -----------------------------
  function getActiveComp() {
    var comp = app.project.activeItem;
    if (!comp || !(comp instanceof CompItem)) throw new Error("Select an active comp first.");
    return comp;
  }

  function findFootageByName(name) {
    for (var i = 1; i <= app.project.numItems; i++) {
      var it = app.project.item(i);
      if (it instanceof FootageItem && it.name === name) return it;
    }
    return null;
  }

  function addFootageLayer(comp, footageName, layerName) {
    var ftg = findFootageByName(footageName);
    if (!ftg) throw new Error('Missing footage: "' + footageName + '" (import first).');
    var ly = comp.layers.add(ftg);
    if (layerName) ly.name = layerName;
    return ly;
  }

  function setLayerCenterAnchor(layer) {
    var t = layer.containingComp.time;
    var r = layer.sourceRectAtTime(t, false);
    layer.property("Transform").property("Anchor Point").setValue([
      r.left + r.width / 2,
      r.top + r.height / 2
    ]);
  }

  function easeAllKeys(prop, influence) {
    influence = influence == null ? 85 : influence;
    var e = new KeyframeEase(0, influence);
    for (var k = 1; k <= prop.numKeys; k++) {
      prop.setTemporalEaseAtKey(k, [e], [e]);
    }
  }

  function addFade(layer, t0, t1, from, to) {
    var o = layer.property("Transform").property("Opacity");
    o.setValueAtTime(t0, from);
    o.setValueAtTime(t1, to);
    easeAllKeys(o, 75);
  }

  function addPosition(layer, t0, t1, p0, p1, influence) {
    var p = layer.property("Transform").property("Position");
    p.setValueAtTime(t0, p0);
    p.setValueAtTime(t1, p1);
    easeAllKeys(p, influence || 80);
  }

  function addScale(layer, t0, t1, s0, s1, influence) {
    var s = layer.property("Transform").property("Scale");
    s.setValueAtTime(t0, [s0, s0]);
    s.setValueAtTime(t1, [s1, s1]);
    easeAllKeys(s, influence || 80);
  }

  // -----------------------------
  // Polymarket-ish animation primitives
  // -----------------------------

  // 1) “Pop” overshoot (fast, clean)
  function polymarketPop(layer, t, baseScale) {
    baseScale = baseScale == null ? 100 : baseScale;
    var s = layer.property("Transform").property("Scale");
    s.setValueAtTime(t, [baseScale * 0.92, baseScale * 0.92]);
    s.setValueAtTime(t + 0.12, [baseScale * 1.05, baseScale * 1.05]);
    s.setValueAtTime(t + 0.26, [baseScale, baseScale]);
    easeAllKeys(s, 90);
  }

  // 2) “Focus-in” (slight blur -> sharp + subtle slide)
  // Uses Fast Box Blur on an adjustment layer above the element (local focus feel)
  function polymarketFocusIn(comp, targetLayer, t) {
    // Create a local adjustment layer above target
    var adj = comp.layers.addSolid([0,0,0], targetLayer.name + "_FOCUS_ADJ", comp.width, comp.height, comp.pixelAspect);
    adj.adjustmentLayer = true;
    adj.moveBefore(targetLayer); // above the target in layer stack
    adj.trackMatteType = TrackMatteType.ALPHA; // will be overridden by setTrackMatte if available

    // If AE supports it, set adjustment layer to use target as matte (so blur affects only that element)
    // Not all versions expose setTrackMatte easily; fallback is global but subtle.
    try {
      adj.setTrackMatte(targetLayer, TrackMatteType.ALPHA);
    } catch (e) {
      // fallback: do nothing (blur will apply globally if enabled; we keep it low)
    }

    var fx = adj.property("Effects").addProperty("ADBE Fast Box Blur");
    fx.property("Blur Radius").setValueAtTime(t, 14);
    fx.property("Blur Radius").setValueAtTime(t + 0.22, 0);
    fx.property("Repeat Edge Pixels").setValue(true);
    easeAllKeys(fx.property("Blur Radius"), 85);

    // Also ease opacity of adj so it doesn't linger
    var o = adj.property("Transform").property("Opacity");
    o.setValueAtTime(t, 100);
    o.setValueAtTime(t + 0.30, 0);
    easeAllKeys(o, 85);

    return adj;
  }

  // 3) Micro drift (the “alive” feel)
  function polymarketDrift(layer, seed) {
    seed = seed || 1;
    var pos = layer.property("Transform").property("Position");
    try {
      pos.expression =
        "seedRandom(" + seed + ", true);\n" +
        "amp = 6; // pixels\n" +
        "spd = 0.25; // slow\n" +
        "p = value;\n" +
        "p + [Math.sin(time*2*Math.PI*spd)*amp, Math.cos(time*2*Math.PI*spd)*amp*0.6];";
    } catch (e) {}
  }

  // -----------------------------
  // Global Polymarket look setup
  // -----------------------------
  function createGlobalLook(comp) {
    // Background solid (dark navy) — keep color neutral; you can tweak in AE
    var bg = comp.layers.addSolid([0.02, 0.02, 0.06], "BG_Solid", comp.width, comp.height, comp.pixelAspect);
    bg.moveToEnd();

    // Gradient Ramp for subtle background energy
    var bgFx = bg.property("Effects").addProperty("ADBE Ramp");
    bgFx.property("Start of Ramp").setValue([comp.width*0.25, comp.height*0.35]);
    bgFx.property("End of Ramp").setValue([comp.width*0.75, comp.height*0.65]);
    // leave colors default or tweak manually in AE

    // Vignette via Adjustment Layer
    var vign = comp.layers.addSolid([0,0,0], "ADJ_Vignette", comp.width, comp.height, comp.pixelAspect);
    vign.adjustmentLayer = true;

    // CC Vignette is not always present; we can approximate with Exposure + Curves optional.
    try {
      var fxV = vign.property("Effects").addProperty("ADBE Lumetri");
      // Keep minimal; tweak manually if you want
    } catch (e) {
      // fallback: nothing
    }

    // Glow/Bloom adjustment
    var bloom = comp.layers.addSolid([0,0,0], "ADJ_Bloom", comp.width, comp.height, comp.pixelAspect);
    bloom.adjustmentLayer = true;
    try {
      var g = bloom.property("Effects").addProperty("ADBE Glow");
      g.property("Glow Threshold").setValue(60);
      g.property("Glow Radius").setValue(70);
      g.property("Glow Intensity").setValue(0.8);
    } catch (e) {}

    // Grain (very subtle). Add Noise is widely available.
    var grain = comp.layers.addSolid([0,0,0], "ADJ_Grain", comp.width, comp.height, comp.pixelAspect);
    grain.adjustmentLayer = true;
    try {
      var n = grain.property("Effects").addProperty("ADBE Noise");
      n.property("Amount of Noise").setValue(2.5);
      // Animate tiny noise wobble
      n.property("Amount of Noise").expression = "2 + (Math.sin(time*6)*0.6);";
    } catch (e) {}

    // Enable motion blur globally (Polymarket look relies on it)
    comp.motionBlur = true;
    comp.shutterAngle = 220; // slightly more cinematic
    comp.shutterPhase = -90;

    return { bg: bg, vignette: vign, bloom: bloom, grain: grain };
  }

  // -----------------------------
  // Component builders (your PNGs)
  // -----------------------------
  function buildCloseButton(comp, opts) {
    // opts: {state:"idle"|"confirmed"|"closing", tIn, tOut, pos:[x,y], name}
    var state = opts.state || "idle";
    var footageName =
      state === "closing" ? "Container-2.png" :
      state === "confirmed" ? "Container-1.png" :
      "Container.png";

    var ly = addFootageLayer(comp, footageName, opts.name || ("Close_" + state));
    setLayerCenterAnchor(ly);
    ly.property("Transform").property("Position").setValue(opts.pos);

    // Motion blur per-layer
    ly.motionBlur = true;

    // In: focus + pop + fade
    addFade(ly, opts.tIn, opts.tIn + 0.10, 0, 100);
    addPosition(ly, opts.tIn, opts.tIn + 0.18, [opts.pos[0], opts.pos[1] + 18], opts.pos, 90);
    polymarketPop(ly, opts.tIn);

    polymarketFocusIn(comp, ly, opts.tIn);

    // Closing state: add subtle pulse if "closing"
    if (state === "closing") {
      try {
        ly.property("Transform").property("Opacity").expression =
          "t=time-" + (opts.tIn).toFixed(3) + ";\n" +
          "base=100; amp=8; freq=1.2;\n" +
          "base-amp*Math.abs(Math.sin(t*Math.PI*freq));";
      } catch (e) {}
    }

    // Out
    if (opts.tOut != null) {
      addFade(ly, opts.tOut - 0.10, opts.tOut, 100, 0);
      addPosition(ly, opts.tOut - 0.10, opts.tOut, opts.pos, [opts.pos[0], opts.pos[1] + 10], 80);
    }

    polymarketDrift(ly, 10 + Math.floor(opts.tIn * 10));
    return ly;
  }

  function buildHitButton(comp, opts) {
    // opts: {variant:"green"|"red", tIn, tOut, pos:[x,y], pressAt, name}
    var footageName = (opts.variant === "red") ? "HitButton-1.png" : "HitButton.png";
    var ly = addFootageLayer(comp, footageName, opts.name || ("Hit_" + opts.variant));
    setLayerCenterAnchor(ly);
    ly.property("Transform").property("Position").setValue(opts.pos);
    ly.motionBlur = true;

    addFade(ly, opts.tIn, opts.tIn + 0.10, 0, 100);
    addPosition(ly, opts.tIn, opts.tIn + 0.16, [opts.pos[0], opts.pos[1] + 20], opts.pos, 90);
    polymarketPop(ly, opts.tIn);
    polymarketFocusIn(comp, ly, opts.tIn);

    // Press micro-interaction (the Polymarket “tap” feel)
    if (opts.pressAt != null) {
      var s = ly.property("Transform").property("Scale");
      s.setValueAtTime(opts.pressAt, [100, 100]);
      s.setValueAtTime(opts.pressAt + 0.05, [96, 96]);
      s.setValueAtTime(opts.pressAt + 0.12, [102, 102]);
      s.setValueAtTime(opts.pressAt + 0.22, [100, 100]);
      easeAllKeys(s, 92);
    }

    if (opts.tOut != null) {
      addFade(ly, opts.tOut - 0.10, opts.tOut, 100, 0);
    }

    polymarketDrift(ly, 30 + (opts.variant === "red" ? 2 : 1));
    return ly;
  }

  // -----------------------------
  // DEMO ENDING SEQUENCE (Polymarket-ish cadence)
  // -----------------------------
  app.beginUndoGroup("Polymarket Look + UI Components");

  var comp = getActiveComp();
  var W = comp.width, H = comp.height;
  var cx = W/2, cy = H/2;

  // 1) Global look
  createGlobalLook(comp);

  // 2) Your “end beat” structure (tweak to match your edit)
  //    This is the section that will make it feel like the Polymarket video:
  //    quick CTA -> closing -> confirm -> final hold
  var t0 = 0.0;

  // Close CTA appears
  buildCloseButton(comp, {
    state: "idle",
    tIn: t0 + 0.20,
    tOut: t0 + 1.45,
    pos: [cx, cy + 360],
    name: "END_Close_IDLE"
  });

  // Closing...
  buildCloseButton(comp, {
    state: "closing",
    tIn: t0 + 1.45,
    tOut: t0 + 2.35,
    pos: [cx, cy + 360],
    name: "END_Close_CLOSING"
  });

  // Confirmed
  buildCloseButton(comp, {
    state: "confirmed",
    tIn: t0 + 2.35,
    tOut: t0 + 3.10,
    pos: [cx, cy + 360],
    name: "END_Close_CONFIRMED"
  });

  // Optional: Green add-to-position ping right before close (dopamine tick)
  buildHitButton(comp, {
    variant: "green",
    tIn: t0 + 0.55,
    tOut: t0 + 1.10,
    pressAt: t0 + 0.80,
    pos: [cx, cy + 520],
    name: "END_Hit_GREEN"
  });

  app.endUndoGroup();

  alert("Done: Global Polymarket look + ending UI sequence added. Tweak timings to match your cut.");
})();
