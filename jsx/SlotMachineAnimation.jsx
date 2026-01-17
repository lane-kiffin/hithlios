/*
 * SLOT MACHINE ANIMATION - After Effects JSX Script
 * ==================================================
 * Polymarket-Style "Focus Snap" + "Lock In" System
 * 
 * Creates the ASSET / LEVERAGE / SIDE selector with:
 * - Focus snapping (blur → sharp)
 * - Soft bloom + glow
 * - Subtle camera push on each lock
 * - Magnetic easing (overshoot, then settle)
 * - Shimmer/scanline pass during spin state
 * 
 * States:
 * - SM-01: Idle (???)
 * - SM-02: Spinning (shimmer)
 * - SM-03: Asset Locked (BTC)
 * - SM-04: Leverage Locked (50x)
 * - SM-05: Fully Revealed (LONG)
 */

(function() {
    
    // ============================================
    // CONFIGURATION
    // ============================================
    
    var SLOT_CONFIG = {
        // Composition settings (1920x1080 landscape - slot area)
        comp: {
            name: "PRE_SlotMachine",
            width: 1920,
            height: 400,
            fps: 60,
            duration: 5
        },
        
        // Slot dimensions
        slot: {
            width: 300,
            height: 120,
            gap: 30,
            cornerRadius: 20
        },
        
        // Timing (seconds)
        timing: {
            idle: 0.5,
            spinStart: 0.5,
            spinDuration: 1.0,
            lock1_asset: 1.5,
            lock2_leverage: 1.9,
            lock3_side: 2.3,
            holdReveal: 0.6,
            total: 3.2
        },
        
        // Animation parameters
        animation: {
            focusSnapFrames: 12,     // frames for blur → sharp
            popScale: [92, 108, 100], // overshoot scale sequence
            slideDistance: 20,        // px for y-slide
            blurMax: 16,              // max blur during spin
            glowIntensity: 1.2,
            shimmerSpeed: 0.3         // seconds per shimmer pass
        },
        
        // Colors (matched to Figma assets)
        colors: {
            background: [0.10, 0.12, 0.18],    // Dark navy #1a1f2e
            slotBg: [0.15, 0.17, 0.23],        // Slot background #252a3a
            slotBorder: [0.25, 0.30, 0.40],    // Border
            text: [1, 1, 1],                    // White text
            labelDim: [0.42, 0.45, 0.50],      // Gray labels #6b7280
            assetGlow: [0.90, 0.40, 0.35],     // Red/coral for BTC
            assetLabel: [0.95, 0.45, 0.40],    // Red label text
            leverageGlow: [0.95, 0.75, 0.25],  // Gold/yellow for 50x
            leverageLabel: [0.95, 0.80, 0.30], // Gold label text
            sideGlow: [0.35, 0.65, 0.95],      // Cyan/blue for LONG
            sideLabel: [0.40, 0.70, 0.95]      // Blue label text
        },
        
        // Content (matches Figma spinning values)
        content: {
            asset: { label: "ASSET", values: ["ETH", "SOL", "DOGE", "BTC"], final: "BTC" },
            leverage: { label: "LEVERAGE", values: ["20x", "30x", "15x", "25x", "40x", "10x", "50x"], final: "50x" },
            side: { label: "SIDE", values: ["LONG", "SHORT", "???"], final: "LONG" }
        },
        
        // Lock icon appears above locked slots
        lockIcon: "🔒"
    };
    
    // ============================================
    // UTILITY FUNCTIONS
    // ============================================
    
    function createKeyframeEase(influence, speed) {
        return new KeyframeEase(influence, speed);
    }
    
    function applyMagneticEasing(property, keyIndex) {
        // Overshoot then settle
        var easeIn = createKeyframeEase(0.2, 100);
        var easeOut = createKeyframeEase(0.8, 60);
        try {
            property.setTemporalEaseAtKey(keyIndex, [easeIn], [easeOut]);
        } catch(e) {}
    }
    
    function applySnapEasing(property, keyIndex) {
        // Quick snap for focus
        var easeIn = createKeyframeEase(0.1, 100);
        var easeOut = createKeyframeEase(0.9, 20);
        try {
            property.setTemporalEaseAtKey(keyIndex, [easeIn], [easeOut]);
        } catch(e) {}
    }
    
    // ============================================
    // SLOT CREATION
    // ============================================
    
    function createSlotContainer(comp, index, label, glowColor) {
        /*
         * Creates a single slot tile with:
         * - Background shape
         * - Label text
         * - Value text (animated)
         * - Glow effect
         */
        
        var slotWidth = SLOT_CONFIG.slot.width;
        var slotHeight = SLOT_CONFIG.slot.height;
        var gap = SLOT_CONFIG.slot.gap;
        var totalWidth = (slotWidth * 3) + (gap * 2);
        var startX = (comp.width - totalWidth) / 2 + slotWidth / 2;
        var posX = startX + (index * (slotWidth + gap));
        var posY = comp.height / 2 + 20;
        
        // Create slot group
        var slotGroup = comp.layers.addShape();
        slotGroup.name = "Slot_" + label;
        
        var contents = slotGroup.property("Contents");
        
        // Background rounded rect
        var bg = contents.addProperty("ADBE Vector Shape - Rect");
        bg.property("Size").setValue([slotWidth, slotHeight]);
        bg.property("Roundness").setValue(SLOT_CONFIG.slot.cornerRadius);
        
        // Background fill
        var bgFill = contents.addProperty("ADBE Vector Graphic - Fill");
        bgFill.property("Color").setValue(SLOT_CONFIG.colors.slotBg);
        bgFill.property("Opacity").setValue(90);
        
        // Border stroke
        var stroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        stroke.property("Color").setValue(SLOT_CONFIG.colors.slotBorder);
        stroke.property("Stroke Width").setValue(2);
        stroke.property("Opacity").setValue(60);
        
        slotGroup.transform.position.setValue([posX, posY]);
        
        // Add glow effect (controlled by expression)
        var glow = slotGroup.property("Effects").addProperty("ADBE Glow");
        glow.name = "SlotGlow";
        glow.property("Glow Threshold").setValue(80);
        glow.property("Glow Radius").setValue(30);
        glow.property("Glow Intensity").setValue(0);
        glow.property("Glow Colors").setValue(2); // A & B Colors
        glow.property("Color A").setValue(glowColor);
        glow.property("Color B").setValue(glowColor);
        
        // Label text
        var labelLayer = comp.layers.addText(label);
        labelLayer.name = "Label_" + label;
        
        var labelProp = labelLayer.property("Source Text");
        var labelDoc = labelProp.value;
        labelDoc.font = "SF Pro Display Medium";
        labelDoc.fontSize = 14;
        labelDoc.fillColor = SLOT_CONFIG.colors.labelDim;
        labelDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        labelDoc.tracking = 120;
        labelProp.setValue(labelDoc);
        
        labelLayer.transform.position.setValue([posX, posY - slotHeight/2 - 20]);
        
        return {
            container: slotGroup,
            label: labelLayer,
            position: [posX, posY],
            glowEffect: glow
        };
    }
    
    function createSlotValue(comp, slotData, contentConfig) {
        /*
         * Creates the value text layer with spin + lock animations
         */
        
        var valueLayer = comp.layers.addText("???");
        valueLayer.name = "Value_" + contentConfig.label;
        
        var textProp = valueLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Heavy";
        textDoc.fontSize = 48;
        textDoc.fillColor = SLOT_CONFIG.colors.text;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        valueLayer.transform.position.setValue([slotData.position[0], slotData.position[1] + 8]);
        
        // Add blur effect for focus snap
        var blur = valueLayer.property("Effects").addProperty("ADBE Gaussian Blur 2");
        blur.name = "FocusBlur";
        blur.property("Blurriness").setValue(0);
        
        return {
            layer: valueLayer,
            textProp: textProp,
            blur: blur
        };
    }
    
    function createShimmerLayer(comp, slotData) {
        /*
         * Creates shimmer/scanline effect during spin
         */
        
        var shimmer = comp.layers.addShape();
        shimmer.name = "Shimmer_" + slotData.label.name.replace("Label_", "");
        
        var contents = shimmer.property("Contents");
        
        // Rectangle for shimmer effect
        var rect = contents.addProperty("ADBE Vector Shape - Rect");
        rect.property("Size").setValue([SLOT_CONFIG.slot.width * 0.3, SLOT_CONFIG.slot.height + 20]);
        
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue([1, 1, 1]); // White shimmer
        fill.property("Opacity").setValue(40);
        
        shimmer.transform.position.setValue(slotData.position);
        
        // Set blend mode to Add
        shimmer.blendingMode = BlendingMode.ADD;
        
        // Mask to slot bounds
        var mask = shimmer.property("Masks").addProperty("Mask");
        var maskPath = mask.property("Mask Path");
        var maskShape = new Shape();
        var hw = SLOT_CONFIG.slot.width / 2;
        var hh = SLOT_CONFIG.slot.height / 2;
        maskShape.vertices = [[-hw, -hh], [hw, -hh], [hw, hh], [-hw, hh]];
        maskShape.closed = true;
        maskPath.setValue(maskShape);
        
        return shimmer;
    }
    
    // ============================================
    // ANIMATION FUNCTIONS
    // ============================================
    
    function animateIdle(slotData, valueData, timing) {
        /*
         * Idle state: ??? with subtle pulse
         */
        
        var container = slotData.container;
        var value = valueData.layer;
        
        // Fade in
        container.transform.opacity.setValueAtTime(0, 0);
        container.transform.opacity.setValueAtTime(timing.idle * 0.5, 100);
        
        value.transform.opacity.setValueAtTime(0, 0);
        value.transform.opacity.setValueAtTime(timing.idle * 0.5, 100);
        
        // Micro scale (98 → 100)
        container.transform.scale.setValueAtTime(0, [98, 98]);
        container.transform.scale.setValueAtTime(timing.idle, [100, 100]);
        applyMagneticEasing(container.transform.scale, 2);
        
        // Subtle breathing glow
        slotData.glowEffect.property("Glow Intensity").expression =
            "var t = time;\n" +
            "if (t < " + timing.spinStart + ") {\n" +
            "  0.2 + Math.sin(t * Math.PI * 2) * 0.1;\n" +
            "} else {\n" +
            "  value;\n" +
            "}";
    }
    
    function animateSpin(comp, valueData, contentConfig, timing, shimmerLayer) {
        /*
         * Spinning state: blur + value cycling + shimmer
         */
        
        var spinStart = timing.spinStart;
        var spinEnd = timing.lock1_asset;
        var spinDur = spinEnd - spinStart;
        
        var value = valueData.layer;
        var blur = valueData.blur;
        var textProp = valueData.textProp;
        
        // Blur during spin
        blur.property("Blurriness").setValueAtTime(spinStart, 0);
        blur.property("Blurriness").setValueAtTime(spinStart + 0.1, SLOT_CONFIG.animation.blurMax);
        
        // Value cycling expression
        textProp.expression =
            "var spinStart = " + spinStart + ";\n" +
            "var spinEnd = " + spinEnd + ";\n" +
            "var values = " + JSON.stringify(contentConfig.values) + ";\n" +
            "var finalValue = '" + contentConfig.final + "';\n" +
            "var t = time;\n" +
            "\n" +
            "if (t < spinStart) {\n" +
            "  '???';\n" +
            "} else if (t < spinEnd) {\n" +
            "  var cycleSpeed = 8; // cycles per second\n" +
            "  var idx = Math.floor((t - spinStart) * cycleSpeed) % values.length;\n" +
            "  values[idx];\n" +
            "} else {\n" +
            "  finalValue;\n" +
            "}";
        
        // Shimmer animation
        if (shimmerLayer) {
            var shimmerStart = spinStart;
            var shimmerEnd = spinEnd;
            
            shimmerLayer.transform.opacity.setValueAtTime(0, 0);
            shimmerLayer.transform.opacity.setValueAtTime(shimmerStart, 0);
            shimmerLayer.transform.opacity.setValueAtTime(shimmerStart + 0.1, 100);
            shimmerLayer.transform.opacity.setValueAtTime(shimmerEnd - 0.1, 100);
            shimmerLayer.transform.opacity.setValueAtTime(shimmerEnd, 0);
            
            // Shimmer position sweep
            var slotW = SLOT_CONFIG.slot.width;
            shimmerLayer.transform.position.expression =
                "var spinStart = " + spinStart + ";\n" +
                "var spinEnd = " + shimmerEnd + ";\n" +
                "var slotW = " + slotW + ";\n" +
                "var basePos = value;\n" +
                "var t = time;\n" +
                "\n" +
                "if (t >= spinStart && t <= spinEnd) {\n" +
                "  var progress = (t - spinStart) / (spinEnd - spinStart);\n" +
                "  var cycles = 3;\n" +
                "  var cyclePos = (progress * cycles) % 1;\n" +
                "  var xOffset = (cyclePos - 0.5) * slotW * 1.5;\n" +
                "  [basePos[0] + xOffset, basePos[1]];\n" +
                "} else {\n" +
                "  basePos;\n" +
                "}";
            
            shimmerLayer.inPoint = shimmerStart;
            shimmerLayer.outPoint = shimmerEnd + 0.1;
        }
    }
    
    function animateLock(slotData, valueData, lockTime, glowColor, isFirst) {
        /*
         * Lock animation: focus snap + pop + glow surge
         */
        
        var container = slotData.container;
        var value = valueData.layer;
        var blur = valueData.blur;
        var glow = slotData.glowEffect;
        
        var snapDur = SLOT_CONFIG.animation.focusSnapFrames / SLOT_CONFIG.comp.fps;
        var popScale = SLOT_CONFIG.animation.popScale;
        var slideY = SLOT_CONFIG.animation.slideDistance;
        
        // Focus snap (blur → sharp)
        blur.property("Blurriness").setValueAtTime(lockTime, SLOT_CONFIG.animation.blurMax);
        blur.property("Blurriness").setValueAtTime(lockTime + snapDur, 0);
        applySnapEasing(blur.property("Blurriness"), blur.property("Blurriness").numKeys);
        
        // Pop scale (92 → 108 → 100)
        container.transform.scale.setValueAtTime(lockTime, [popScale[0], popScale[0]]);
        container.transform.scale.setValueAtTime(lockTime + 0.08, [popScale[1], popScale[1]]);
        container.transform.scale.setValueAtTime(lockTime + 0.2, [popScale[2], popScale[2]]);
        
        value.transform.scale.setValueAtTime(lockTime, [popScale[0], popScale[0]]);
        value.transform.scale.setValueAtTime(lockTime + 0.08, [popScale[1], popScale[1]]);
        value.transform.scale.setValueAtTime(lockTime + 0.2, [popScale[2], popScale[2]]);
        
        // Apply magnetic easing to scale
        for (var i = container.transform.scale.numKeys - 2; i <= container.transform.scale.numKeys; i++) {
            applyMagneticEasing(container.transform.scale, i);
        }
        
        // Y slide (pop up slightly)
        var baseY = slotData.position[1] + 8;
        value.transform.position.setValueAtTime(lockTime, [slotData.position[0], baseY + slideY/2]);
        value.transform.position.setValueAtTime(lockTime + 0.15, [slotData.position[0], baseY - slideY/4]);
        value.transform.position.setValueAtTime(lockTime + 0.25, [slotData.position[0], baseY]);
        
        // Glow surge
        glow.property("Glow Intensity").setValueAtTime(lockTime, 0.3);
        glow.property("Glow Intensity").setValueAtTime(lockTime + 0.1, SLOT_CONFIG.animation.glowIntensity);
        glow.property("Glow Intensity").setValueAtTime(lockTime + 0.4, 0.8);
        
        // Update glow color
        glow.property("Color A").setValueAtTime(lockTime, glowColor);
        glow.property("Color B").setValueAtTime(lockTime, glowColor);
        
        // Highlight sweep (optional)
        // This would be a separate shape layer - simplified here
    }
    
    function animateFinalReveal(comp, allSlots, timing) {
        /*
         * Final reveal: all slots glow together
         */
        
        var revealTime = timing.lock3_side + 0.2;
        
        for (var i = 0; i < allSlots.length; i++) {
            var slot = allSlots[i];
            var glow = slot.slotData.glowEffect;
            
            // Final glow swell
            glow.property("Glow Intensity").setValueAtTime(revealTime, 0.8);
            glow.property("Glow Intensity").setValueAtTime(revealTime + 0.15, 1.4);
            glow.property("Glow Intensity").setValueAtTime(revealTime + 0.4, 1.0);
        }
        
        // Confirmation shimmer across all
        var confirmShimmer = comp.layers.addShape();
        confirmShimmer.name = "Confirm_Shimmer";
        
        var contents = confirmShimmer.property("Contents");
        var rect = contents.addProperty("ADBE Vector Shape - Rect");
        rect.property("Size").setValue([50, 500]);
        
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue([1, 1, 1]); // White shimmer
        fill.property("Opacity").setValue(50);
        
        confirmShimmer.blendingMode = BlendingMode.ADD;
        
        // Sweep across
        var startX = -100;
        var endX = comp.width + 100;
        
        confirmShimmer.transform.position.setValueAtTime(revealTime, [startX, comp.height / 2 + 20]);
        confirmShimmer.transform.position.setValueAtTime(revealTime + 0.3, [endX, comp.height / 2 + 20]);
        
        confirmShimmer.transform.opacity.setValueAtTime(revealTime, 0);
        confirmShimmer.transform.opacity.setValueAtTime(revealTime + 0.05, 80);
        confirmShimmer.transform.opacity.setValueAtTime(revealTime + 0.25, 80);
        confirmShimmer.transform.opacity.setValueAtTime(revealTime + 0.3, 0);
        
        confirmShimmer.inPoint = revealTime;
        confirmShimmer.outPoint = revealTime + 0.4;
    }
    
    function createCameraNull(comp, timing) {
        /*
         * Camera push effect on each lock
         */
        
        var camNull = comp.layers.addNull();
        camNull.name = "Camera_Push";
        camNull.transform.anchorPoint.setValue([comp.width/2, comp.height/2]);
        camNull.transform.position.setValue([comp.width/2, comp.height/2]);
        
        // Subtle zoom on each lock
        var baseScale = 100;
        var pushScale = 102;
        
        // Lock 1
        camNull.transform.scale.setValueAtTime(timing.lock1_asset, [baseScale, baseScale]);
        camNull.transform.scale.setValueAtTime(timing.lock1_asset + 0.15, [pushScale, pushScale]);
        camNull.transform.scale.setValueAtTime(timing.lock1_asset + 0.3, [baseScale, baseScale]);
        
        // Lock 2
        camNull.transform.scale.setValueAtTime(timing.lock2_leverage, [baseScale, baseScale]);
        camNull.transform.scale.setValueAtTime(timing.lock2_leverage + 0.15, [pushScale + 0.5, pushScale + 0.5]);
        camNull.transform.scale.setValueAtTime(timing.lock2_leverage + 0.3, [baseScale, baseScale]);
        
        // Lock 3
        camNull.transform.scale.setValueAtTime(timing.lock3_side, [baseScale, baseScale]);
        camNull.transform.scale.setValueAtTime(timing.lock3_side + 0.15, [pushScale + 1, pushScale + 1]);
        camNull.transform.scale.setValueAtTime(timing.lock3_side + 0.3, [baseScale + 1, baseScale + 1]);
        
        return camNull;
    }
    
    // ============================================
    // MAIN BUILD FUNCTION
    // ============================================
    
    function buildSlotMachine() {
        app.beginUndoGroup("Create Slot Machine Animation");
        
        try {
            // Create precomp
            var comp = app.project.items.addComp(
                SLOT_CONFIG.comp.name,
                SLOT_CONFIG.comp.width,
                SLOT_CONFIG.comp.height,
                1,
                SLOT_CONFIG.comp.duration,
                SLOT_CONFIG.comp.fps
            );
            
            comp.bgColor = SLOT_CONFIG.colors.background;
            
            var timing = SLOT_CONFIG.timing;
            var content = SLOT_CONFIG.content;
            var colors = SLOT_CONFIG.colors;
            
            // Create camera null for push effects
            var camNull = createCameraNull(comp, timing);
            
            // ========== CREATE SLOTS ==========
            
            // Asset slot (index 0)
            var assetSlot = createSlotContainer(comp, 0, content.asset.label, colors.assetGlow);
            var assetValue = createSlotValue(comp, assetSlot, content.asset);
            var assetShimmer = createShimmerLayer(comp, assetSlot);
            
            // Leverage slot (index 1)
            var leverageSlot = createSlotContainer(comp, 1, content.leverage.label, colors.leverageGlow);
            var leverageValue = createSlotValue(comp, leverageSlot, content.leverage);
            var leverageShimmer = createShimmerLayer(comp, leverageSlot);
            
            // Side slot (index 2)
            var sideSlot = createSlotContainer(comp, 2, content.side.label, colors.sideGlow);
            var sideValue = createSlotValue(comp, sideSlot, content.side);
            var sideShimmer = createShimmerLayer(comp, sideSlot);
            
            // ========== PARENT TO CAMERA NULL ==========
            
            assetSlot.container.parent = camNull;
            assetSlot.label.parent = camNull;
            assetValue.layer.parent = camNull;
            assetShimmer.parent = camNull;
            
            leverageSlot.container.parent = camNull;
            leverageSlot.label.parent = camNull;
            leverageValue.layer.parent = camNull;
            leverageShimmer.parent = camNull;
            
            sideSlot.container.parent = camNull;
            sideSlot.label.parent = camNull;
            sideValue.layer.parent = camNull;
            sideShimmer.parent = camNull;
            
            // ========== ANIMATE IDLE ==========
            
            animateIdle(assetSlot, assetValue, timing);
            animateIdle(leverageSlot, leverageValue, timing);
            animateIdle(sideSlot, sideValue, timing);
            
            // ========== ANIMATE SPIN ==========
            
            // Asset spins until lock1
            animateSpin(comp, assetValue, content.asset, {
                spinStart: timing.spinStart,
                lock1_asset: timing.lock1_asset
            }, assetShimmer);
            
            // Leverage spins until lock2
            animateSpin(comp, leverageValue, content.leverage, {
                spinStart: timing.spinStart,
                lock1_asset: timing.lock2_leverage
            }, leverageShimmer);
            
            // Side spins until lock3
            animateSpin(comp, sideValue, content.side, {
                spinStart: timing.spinStart,
                lock1_asset: timing.lock3_side
            }, sideShimmer);
            
            // ========== ANIMATE LOCKS ==========
            
            animateLock(assetSlot, assetValue, timing.lock1_asset, colors.assetGlow, true);
            animateLock(leverageSlot, leverageValue, timing.lock2_leverage, colors.leverageGlow, false);
            animateLock(sideSlot, sideValue, timing.lock3_side, colors.sideGlow, false);
            
            // ========== FINAL REVEAL ==========
            
            var allSlots = [
                { slotData: assetSlot, valueData: assetValue },
                { slotData: leverageSlot, valueData: leverageValue },
                { slotData: sideSlot, valueData: sideValue }
            ];
            
            animateFinalReveal(comp, allSlots, timing);
            
            // ========== ADD MARKERS ==========
            
            comp.markerProperty.setValueAtTime(timing.spinStart, new MarkerValue("SPIN_START"));
            comp.markerProperty.setValueAtTime(timing.lock1_asset, new MarkerValue("LOCK_ASSET"));
            comp.markerProperty.setValueAtTime(timing.lock2_leverage, new MarkerValue("LOCK_LEVERAGE"));
            comp.markerProperty.setValueAtTime(timing.lock3_side, new MarkerValue("LOCK_SIDE"));
            comp.markerProperty.setValueAtTime(timing.lock3_side + timing.holdReveal, new MarkerValue("REVEAL_COMPLETE"));
            
            alert("Slot Machine Animation created!\n\n" +
                  "Composition: " + SLOT_CONFIG.comp.name + "\n" +
                  "Duration: " + SLOT_CONFIG.comp.duration + " seconds\n\n" +
                  "Timeline:\n" +
                  "- 0.0s: Idle (???)\n" +
                  "- " + timing.spinStart + "s: Spin starts\n" +
                  "- " + timing.lock1_asset + "s: ASSET locks (BTC)\n" +
                  "- " + timing.lock2_leverage + "s: LEVERAGE locks (50x)\n" +
                  "- " + timing.lock3_side + "s: SIDE locks (LONG)\n" +
                  "- " + (timing.lock3_side + timing.holdReveal) + "s: Fully revealed\n\n" +
                  "To use with HitOneHypeVideo:\n" +
                  "Drop PRE_SlotMachine into main comp as intro");
            
        } catch(e) {
            alert("Error creating slot machine:\n" + e.toString());
        }
        
        app.endUndoGroup();
    }
    
    // ============================================
    // EXPORT TO GLOBAL
    // ============================================
    
    $.global.HitOneSlotMachine = {
        config: SLOT_CONFIG,
        build: buildSlotMachine,
        createSlot: createSlotContainer,
        animateLock: animateLock
    };
    
    // ============================================
    // RUN
    // ============================================
    
    buildSlotMachine();
    
})();

