/*
 * HIT ONE HYPE VIDEO - After Effects JSX Script
 * =============================================
 * Trade Progression Animation Generator
 * 
 * This script creates a dynamic hype video showcasing
 * the high-leverage trading experience with:
 * - Number counter animations
 * - Chart line reveals
 * - Confetti bursts at milestones
 * - Celebration effects (25%, 50%, 75%, 100%, 2X)
 * - Slider and button micro-interactions
 * 
 * Usage: File > Scripts > Run Script File...
 */

(function() {
    // ============================================
    // CONFIGURATION
    // ============================================
    
    var CONFIG = {
        // Composition settings (1920x1080 landscape)
        comp: {
            name: "HIT_ONE_Hype_Video",
            width: 1920,
            height: 1080,
            fps: 60,
            duration: 15, // seconds
            bgColor: [0.05, 0.05, 0.08] // Deep dark blue
        },
        
        // Timing (in seconds)
        timing: {
            fadeIn: 0.5,
            beatDuration: 1.2,
            celebrationDuration: 0.8,
            transitionGap: 0.1
        },
        
        // Colors (RGB 0-1)
        colors: {
            profit: [0.2, 0.9, 0.4],      // Green
            loss: [0.9, 0.2, 0.2],        // Red
            milestone: [1.0, 0.85, 0.2],  // Yellow/Gold
            white: [1, 1, 1],
            darkGreen: [0.1, 0.25, 0.15],
            glow: [0.3, 1.0, 0.5]
        },
        
        // Trade progression data (matches Figma assets)
        beats: [
            { time: 0.5,  pnl: 0,      percent: 0,   positionDelta: 0,     celebration: null },
            { time: 2.0,  pnl: 0,      percent: 0,   positionDelta: 0,     celebration: null },
            { time: 3.5,  pnl: 31.87,  percent: 25,  positionDelta: 0,     celebration: "25%" },
            { time: 5.0,  pnl: 31.87,  percent: 25,  positionDelta: 0,     celebration: "⭐" },
            { time: 6.5,  pnl: 63.75,  percent: 50,  positionDelta: 13.75, celebration: "50%" },
            { time: 8.0,  pnl: 63.75,  percent: 50,  positionDelta: 13.75, celebration: "🔥" },
            { time: 9.5,  pnl: 95.63,  percent: 75,  positionDelta: 45.63, celebration: null },
            { time: 10.5, pnl: 95.63,  percent: 75,  positionDelta: 45.63, celebration: "BUYING" },
            { time: 12.0, pnl: 127.50, percent: 100, positionDelta: 0,     celebration: null },
            { time: 13.5, pnl: 127.50, percent: 100, positionDelta: 0,     celebration: "2X" }
        ],
        
        // UI values from Figma
        ui: {
            balance: 4872.50,
            position: 50.00,
            timer: 45.3
        }
    };
    
    // ============================================
    // UTILITY FUNCTIONS
    // ============================================
    
    function hexToRGB(hex) {
        var r = parseInt(hex.slice(1, 3), 16) / 255;
        var g = parseInt(hex.slice(3, 5), 16) / 255;
        var b = parseInt(hex.slice(5, 7), 16) / 255;
        return [r, g, b];
    }
    
    function easeOutExpo(t) {
        return t === 1 ? 1 : 1 - Math.pow(2, -10 * t);
    }
    
    function setKeyframeEasing(property, keyIndex, easeType) {
        try {
            if (!property || property.numKeys < keyIndex) return;
            
            var easeIn = new KeyframeEase(0.1, 80);
            var easeOut = new KeyframeEase(0.9, 80);
            
            if (easeType === "easeOutExpo") {
                easeIn = new KeyframeEase(0.1, 100);
                easeOut = new KeyframeEase(0.9, 20);
            } else if (easeType === "easeOutBack") {
                easeIn = new KeyframeEase(0.3, 100);
                easeOut = new KeyframeEase(0.8, 50);
            } else if (easeType === "bounce") {
                easeIn = new KeyframeEase(0.5, 100);
                easeOut = new KeyframeEase(0.5, 100);
            }
            
            property.setTemporalEaseAtKey(keyIndex, [easeIn], [easeOut]);
        } catch(e) {
            // Silently fail - easing is non-critical
        }
    }
    
    // ============================================
    // LAYER CREATION FUNCTIONS
    // ============================================
    
    function createGradientBackground(comp) {
        // Create solid black background
        var bgLayer = comp.layers.addSolid(
            [0, 0, 0],  // Black
            "BG_Solid",
            CONFIG.comp.width,
            CONFIG.comp.height,
            1
        );
        bgLayer.moveToEnd();
        
        return bgLayer;
    }
    
    function createTradeCard(comp) {
        // Main glassmorphism trade card
        var cardGroup = comp.layers.addShape();
        cardGroup.name = "Trade_Card";
        
        var contents = cardGroup.property("Contents");
        
        // Card background with rounded corners
        var cardRect = contents.addProperty("ADBE Vector Shape - Rect");
        cardRect.property("Size").setValue([980, 480]);
        cardRect.property("Roundness").setValue(40);
        
        // Dark green fill with transparency
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue(CONFIG.colors.darkGreen);
        fill.property("Opacity").setValue(80);
        
        // Subtle stroke
        var stroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        stroke.property("Color").setValue([0.3, 0.6, 0.4]);
        stroke.property("Stroke Width").setValue(2);
        stroke.property("Opacity").setValue(40);
        
        cardGroup.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45]);
        
        // Animate fade in
        cardGroup.transform.opacity.setValueAtTime(0, 0);
        cardGroup.transform.opacity.setValueAtTime(CONFIG.timing.fadeIn, 100);
        setKeyframeEasing(cardGroup.transform.opacity, 1, "easeOutExpo");
        setKeyframeEasing(cardGroup.transform.opacity, 2, "easeOutExpo");
        
        return cardGroup;
    }
    
    function createCardGlow(comp, cardLayer) {
        // Pulsing glow behind card
        var glow = comp.layers.addShape();
        glow.name = "Card_Glow";
        try { glow.moveAfter(cardLayer); } catch(e) {}
        
        var contents = glow.property("Contents");
        var ellipse = contents.addProperty("ADBE Vector Shape - Ellipse");
        ellipse.property("Size").setValue([900, 400]);
        
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue(CONFIG.colors.glow);
        fill.property("Opacity").setValue(20);
        
        glow.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45]);
        
        // Apply blur
        var blur = glow.property("Effects").addProperty("ADBE Gaussian Blur 2");
        blur.property("Blurriness").setValue(80);
        
        // Pulsing scale animation (looped via expression)
        glow.transform.scale.expression = 
            "freq = 2;\n" +
            "amplitude = 5;\n" +
            "baseScale = 100;\n" +
            "pulse = Math.sin(time * Math.PI * freq) * amplitude;\n" +
            "[baseScale + pulse, baseScale + pulse]";
        
        return glow;
    }
    
    function createStatusIndicator(comp) {
        // WINNING indicator with pulsing green dot
        var statusGroup = comp.layers.addShape();
        statusGroup.name = "Status_WINNING";
        
        var contents = statusGroup.property("Contents");
        
        // Green dot
        var dotGroup = contents.addProperty("ADBE Vector Group");
        dotGroup.name = "Dot";
        var dot = dotGroup.property("Contents").addProperty("ADBE Vector Shape - Ellipse");
        dot.property("Size").setValue([16, 16]);
        var dotFill = dotGroup.property("Contents").addProperty("ADBE Vector Graphic - Fill");
        dotFill.property("Color").setValue(CONFIG.colors.profit);
        
        statusGroup.transform.position.setValue([CONFIG.comp.width/2 - 420, CONFIG.comp.height * 0.45 - 200]);
        
        // Pulsing dot expression
        var dotScale = dotGroup.property("Transform").property("Scale");
        dotScale.expression = 
            "freq = 1.5;\n" +
            "amplitude = 15;\n" +
            "baseScale = 100;\n" +
            "pulse = Math.sin(time * Math.PI * freq) * amplitude;\n" +
            "[baseScale + pulse, baseScale + pulse]";
        
        return statusGroup;
    }
    
    function createPnLCounter(comp) {
        // Main P&L text layer with expression-driven counter
        var pnlLayer = comp.layers.addText("+$0.00");
        pnlLayer.name = "PnL_Counter";
        
        var textProp = pnlLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Bold";
        textDoc.fontSize = 120;
        textDoc.fillColor = CONFIG.colors.white;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        pnlLayer.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45 - 20]);
        
        // Create slider control for value
        var slider = pnlLayer.property("Effects").addProperty("ADBE Slider Control");
        slider.name = "PnL Value";
        
        // Expression to format as currency
        textProp.expression = 
            "var val = effect('PnL Value')('Slider');\n" +
            "var prefix = val >= 0 ? '+$' : '-$';\n" +
            "prefix + Math.abs(val).toFixed(2);";
        
        // Animate PnL values based on beats
        var sliderProp = slider.property("Slider");
        for (var i = 0; i < CONFIG.beats.length; i++) {
            var beat = CONFIG.beats[i];
            sliderProp.setValueAtTime(beat.time, beat.pnl);
            if (i > 0) {
                setKeyframeEasing(sliderProp, i + 1, "easeOutExpo");
            }
        }
        
        return pnlLayer;
    }
    
    function createPercentIndicator(comp) {
        // Percentage indicator (↑ XX%)
        var percentLayer = comp.layers.addText("↑ 0%");
        percentLayer.name = "Percent_Indicator";
        
        var textProp = percentLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Semibold";
        textDoc.fontSize = 48;
        textDoc.fillColor = CONFIG.colors.profit;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        percentLayer.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45 + 60]);
        
        // Slider for percentage
        var slider = percentLayer.property("Effects").addProperty("ADBE Slider Control");
        slider.name = "Percent Value";
        
        textProp.expression = 
            "var val = Math.round(effect('Percent Value')('Slider'));\n" +
            "'↑ ' + val + '%'";
        
        var sliderProp = slider.property("Slider");
        for (var i = 0; i < CONFIG.beats.length; i++) {
            var beat = CONFIG.beats[i];
            sliderProp.setValueAtTime(beat.time, beat.percent);
            if (i > 0) {
                setKeyframeEasing(sliderProp, i + 1, "easeOutExpo");
            }
        }
        
        // Fade in when percentage > 0
        percentLayer.transform.opacity.expression =
            "effect('Percent Value')('Slider') > 0 ? 100 : 0";
        
        return percentLayer;
    }
    
    function createChartLine(comp) {
        // Animated chart line that rises with gains
        var chartGroup = comp.layers.addShape();
        chartGroup.name = "Chart_Line";
        
        var contents = chartGroup.property("Contents");
        
        // Grid lines (background)
        for (var i = 0; i < 5; i++) {
            var gridLine = contents.addProperty("ADBE Vector Shape - Rect");
            gridLine.property("Size").setValue([800, 1]);
            gridLine.property("Position").setValue([0, -80 + (i * 40)]);
        }
        var gridFill = contents.addProperty("ADBE Vector Graphic - Fill");
        gridFill.property("Color").setValue([0.3, 0.4, 0.35]);
        gridFill.property("Opacity").setValue(30);
        
        // Main chart path (animated)
        var pathGroup = contents.addProperty("ADBE Vector Group");
        pathGroup.name = "ChartPath";
        var path = pathGroup.property("Contents").addProperty("ADBE Vector Shape - Group");
        
        var pathStroke = pathGroup.property("Contents").addProperty("ADBE Vector Graphic - Stroke");
        pathStroke.property("Color").setValue(CONFIG.colors.profit);
        pathStroke.property("Stroke Width").setValue(4);
        pathStroke.property("Line Cap").setValue(2); // Round
        
        chartGroup.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45 + 140]);
        
        // Add trim paths for reveal animation
        var trim = pathGroup.property("Contents").addProperty("ADBE Vector Filter - Trim");
        trim.property("End").setValueAtTime(0, 0);
        trim.property("End").setValueAtTime(CONFIG.beats[2].time, 100);
        setKeyframeEasing(trim.property("End"), 1, "easeOutExpo");
        setKeyframeEasing(trim.property("End"), 2, "easeOutExpo");
        
        // Path animation expression based on PnL
        var pathProp = path.property("Path");
        pathProp.expression =
            "// Get PnL from counter layer\n" +
            "var pnlLayer = thisComp.layer('PnL_Counter');\n" +
            "var pnl = pnlLayer.effect('PnL Value')('Slider');\n" +
            "var maxPnl = 127.5;\n" +
            "var heightFactor = pnl / maxPnl;\n" +
            "\n" +
            "// Chart dimensions\n" +
            "var w = 700;\n" +
            "var h = 120;\n" +
            "\n" +
            "// Create path points\n" +
            "var startX = -w/2;\n" +
            "var endX = w/2;\n" +
            "var startY = 50;\n" +
            "var endY = 50 - (h * heightFactor);\n" +
            "\n" +
            "createPath(\n" +
            "  [[startX, startY], [0, startY - (h * heightFactor * 0.5)], [endX, endY]],\n" +
            "  [[0,0], [100, 0], [0, 0]],\n" +
            "  [[0,0], [-100, 0], [0, 0]],\n" +
            "  false\n" +
            ");";
        
        return chartGroup;
    }
    
    function createEntryDot(comp) {
        // Entry point dot on chart
        var dot = comp.layers.addShape();
        dot.name = "Entry_Dot";
        
        var contents = dot.property("Contents");
        var ellipse = contents.addProperty("ADBE Vector Shape - Ellipse");
        ellipse.property("Size").setValue([20, 20]);
        
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue([1, 1, 1]);
        
        // Outer glow ring
        var glowRing = contents.addProperty("ADBE Vector Shape - Ellipse");
        glowRing.property("Size").setValue([36, 36]);
        var glowStroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        glowStroke.property("Color").setValue(CONFIG.colors.profit);
        glowStroke.property("Stroke Width").setValue(3);
        glowStroke.property("Opacity").setValue(60);
        
        dot.transform.position.setValue([CONFIG.comp.width/2 - 350, CONFIG.comp.height * 0.45 + 190]);
        
        // Pulsing animation
        dot.transform.scale.expression =
            "freq = 2;\n" +
            "amp = 10;\n" +
            "base = 100;\n" +
            "s = base + Math.sin(time * Math.PI * freq) * amp;\n" +
            "[s, s]";
        
        return dot;
    }
    
    function createEndpointDot(comp) {
        // Moving endpoint dot that follows chart
        var dot = comp.layers.addShape();
        dot.name = "Endpoint_Dot";
        
        var contents = dot.property("Contents");
        
        // Glow
        var glow = contents.addProperty("ADBE Vector Shape - Ellipse");
        glow.property("Size").setValue([60, 60]);
        var glowFill = contents.addProperty("ADBE Vector Graphic - Fill");
        glowFill.property("Color").setValue(CONFIG.colors.glow);
        glowFill.property("Opacity").setValue(40);
        
        // Core dot
        var core = contents.addProperty("ADBE Vector Shape - Ellipse");
        core.property("Size").setValue([24, 24]);
        var coreFill = contents.addProperty("ADBE Vector Graphic - Fill");
        coreFill.property("Color").setValue(CONFIG.colors.profit);
        
        // Inner highlight
        var inner = contents.addProperty("ADBE Vector Shape - Ellipse");
        inner.property("Size").setValue([12, 12]);
        var innerFill = contents.addProperty("ADBE Vector Graphic - Fill");
        innerFill.property("Color").setValue([1, 1, 1]);
        
        // Apply blur to glow
        var blur = dot.property("Effects").addProperty("ADBE Gaussian Blur 2");
        blur.property("Blurriness").setValue(20);
        
        // Position follows chart endpoint
        dot.transform.position.expression =
            "var pnlLayer = thisComp.layer('PnL_Counter');\n" +
            "var pnl = pnlLayer.effect('PnL Value')('Slider');\n" +
            "var maxPnl = 127.5;\n" +
            "var heightFactor = pnl / maxPnl;\n" +
            "\n" +
            "var baseX = thisComp.width/2 + 350;\n" +
            "var baseY = thisComp.height * 0.35 + 190;\n" +
            "var maxRise = 120;\n" +
            "\n" +
            "[baseX, baseY - (maxRise * heightFactor)]";
        
        // Scale increases with gains
        dot.transform.scale.expression =
            "var pnlLayer = thisComp.layer('PnL_Counter');\n" +
            "var pnl = pnlLayer.effect('PnL Value')('Slider');\n" +
            "var scale = 100 + (pnl / 127.5) * 30;\n" +
            "var pulse = Math.sin(time * Math.PI * 3) * 5;\n" +
            "[scale + pulse, scale + pulse]";
        
        return dot;
    }
    
    function createConfettiSystem(comp, triggerTime, intensity) {
        // Particle-like confetti using shape layers
        var confettiNull = comp.layers.addNull();
        confettiNull.name = "Confetti_" + triggerTime;
        confettiNull.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.3]);
        
        var particleColors = [
            [1, 0.85, 0.2],    // Gold
            [0.2, 0.9, 0.4],   // Green
            [1, 0.5, 0.2],     // Orange
            [0.3, 0.8, 1],     // Cyan
            [1, 0.4, 0.6]      // Pink
        ];
        
        var numParticles = intensity === "high" ? 40 : 20;
        
        for (var i = 0; i < numParticles; i++) {
            var particle = comp.layers.addShape();
            particle.name = "Confetti_Particle_" + i;
            try { particle.parent = confettiNull; } catch(e) {}
            
            var contents = particle.property("Contents");
            
            // Random shape (circle or rectangle)
            if (Math.random() > 0.5) {
                var shape = contents.addProperty("ADBE Vector Shape - Ellipse");
                shape.property("Size").setValue([8 + Math.random() * 8, 8 + Math.random() * 8]);
            } else {
                var shape = contents.addProperty("ADBE Vector Shape - Rect");
                shape.property("Size").setValue([6 + Math.random() * 6, 12 + Math.random() * 12]);
                try { shape.property("Roundness").setValue(2); } catch(e) {}
            }
            
            var fill = contents.addProperty("ADBE Vector Graphic - Fill");
            var colorIndex = Math.floor(Math.random() * particleColors.length);
            fill.property("Color").setValue(particleColors[colorIndex]);
            
            // Random explosion trajectory
            var angle = (Math.random() * Math.PI * 2);
            var speed = 300 + Math.random() * 400;
            var startX = 0;
            var startY = 0;
            var endX = Math.cos(angle) * speed;
            var endY = Math.sin(angle) * speed + 600; // Gravity effect
            
            // Position animation
            particle.transform.position.setValueAtTime(triggerTime, [startX, startY]);
            particle.transform.position.setValueAtTime(triggerTime + 0.6, [endX * 0.7, endY * 0.4]);
            particle.transform.position.setValueAtTime(triggerTime + 1.2, [endX, endY]);
            
            // Rotation
            particle.transform.rotation.setValueAtTime(triggerTime, 0);
            particle.transform.rotation.setValueAtTime(triggerTime + 1.2, 360 + Math.random() * 720);
            
            // Opacity fade out
            particle.transform.opacity.setValueAtTime(triggerTime, 100);
            particle.transform.opacity.setValueAtTime(triggerTime + 0.8, 80);
            particle.transform.opacity.setValueAtTime(triggerTime + 1.2, 0);
            
            // Scale pop
            particle.transform.scale.setValueAtTime(triggerTime, [0, 0]);
            particle.transform.scale.setValueAtTime(triggerTime + 0.1, [120, 120]);
            particle.transform.scale.setValueAtTime(triggerTime + 1.2, [60, 60]);
            
            // Set layer in/out points
            try {
                particle.inPoint = triggerTime;
                particle.outPoint = triggerTime + 1.3;
            } catch(e) {}
            
            // Apply easing
            for (var k = 1; k <= 3; k++) {
                try {
                    setKeyframeEasing(particle.transform.position, k, "easeOutExpo");
                } catch(e) {}
            }
        }
        
        return confettiNull;
    }
    
    function createMilestoneText(comp, text, time, style) {
        // Large celebration text (25%, 50%, 2X!, etc.)
        var textLayer = comp.layers.addText(text);
        textLayer.name = "Milestone_" + text.replace(/[^a-zA-Z0-9]/g, "");
        
        var textProp = textLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Heavy";
        textDoc.fontSize = style === "2X" ? 200 : 160;
        textDoc.fillColor = CONFIG.colors.milestone;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        textLayer.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45]);
        
        // Slam-in animation with overshoot
        textLayer.transform.scale.setValueAtTime(time, [0, 0]);
        textLayer.transform.scale.setValueAtTime(time + 0.15, [130, 130]);
        textLayer.transform.scale.setValueAtTime(time + 0.3, [100, 100]);
        
        textLayer.transform.opacity.setValueAtTime(time, 0);
        textLayer.transform.opacity.setValueAtTime(time + 0.1, 100);
        textLayer.transform.opacity.setValueAtTime(time + CONFIG.timing.celebrationDuration - 0.2, 100);
        textLayer.transform.opacity.setValueAtTime(time + CONFIG.timing.celebrationDuration, 0);
        
        // Easing
        setKeyframeEasing(textLayer.transform.scale, 1, "easeOutBack");
        setKeyframeEasing(textLayer.transform.scale, 2, "easeOutBack");
        setKeyframeEasing(textLayer.transform.scale, 3, "easeOutBack");
        
        textLayer.inPoint = time;
        textLayer.outPoint = time + CONFIG.timing.celebrationDuration;
        
        // Add glow effect
        var glow = textLayer.property("Effects").addProperty("ADBE Glow");
        glow.property("Glow Threshold").setValue(60);
        glow.property("Glow Radius").setValue(30);
        glow.property("Glow Intensity").setValue(1.5);
        
        return textLayer;
    }
    
    function createBuyingOverlay(comp, time) {
        // BUYING overlay with circular pulse
        var group = comp.layers.addNull();
        group.name = "Buying_Overlay";
        
        // Circular pulse
        var pulse = comp.layers.addShape();
        pulse.name = "Buying_Pulse";
        pulse.parent = group;
        
        var contents = pulse.property("Contents");
        var ellipse = contents.addProperty("ADBE Vector Shape - Ellipse");
        ellipse.property("Size").setValue([300, 300]);
        
        var stroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        stroke.property("Color").setValue(CONFIG.colors.profit);
        stroke.property("Stroke Width").setValue(8);
        
        pulse.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45]);
        
        // Expand and fade
        pulse.transform.scale.setValueAtTime(time, [50, 50]);
        pulse.transform.scale.setValueAtTime(time + 0.6, [150, 150]);
        
        pulse.transform.opacity.setValueAtTime(time, 80);
        pulse.transform.opacity.setValueAtTime(time + 0.6, 0);
        
        pulse.inPoint = time;
        pulse.outPoint = time + 0.7;
        
        // BUYING text
        var buyingText = comp.layers.addText("BUYING");
        buyingText.name = "Buying_Text";
        
        var textProp = buyingText.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Bold";
        textDoc.fontSize = 72;
        textDoc.fillColor = CONFIG.colors.profit;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        buyingText.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45 - 80]);
        
        buyingText.transform.scale.setValueAtTime(time, [0, 0]);
        buyingText.transform.scale.setValueAtTime(time + 0.2, [110, 110]);
        buyingText.transform.scale.setValueAtTime(time + 0.35, [100, 100]);
        
        buyingText.transform.opacity.setValueAtTime(time, 0);
        buyingText.transform.opacity.setValueAtTime(time + 0.1, 100);
        buyingText.transform.opacity.setValueAtTime(time + 0.7, 0);
        
        buyingText.inPoint = time;
        buyingText.outPoint = time + 0.8;
        
        // + $50.00 text
        var amountText = comp.layers.addText("+ $50.00");
        amountText.name = "Buying_Amount";
        
        var amountProp = amountText.property("Source Text");
        var amountDoc = amountProp.value;
        amountDoc.font = "SF Pro Display Semibold";
        amountDoc.fontSize = 48;
        amountDoc.fillColor = CONFIG.colors.profit;
        amountDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        amountProp.setValue(amountDoc);
        
        amountText.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45 + 20]);
        
        amountText.transform.opacity.setValueAtTime(time + 0.15, 0);
        amountText.transform.opacity.setValueAtTime(time + 0.3, 100);
        amountText.transform.opacity.setValueAtTime(time + 0.7, 0);
        
        amountText.inPoint = time;
        amountText.outPoint = time + 0.8;
        
        return group;
    }
    
    function create2XCelebration(comp, time) {
        // Ultimate 2X celebration with money bag
        
        // 2X text
        var twoX = createMilestoneText(comp, "2X!", time, "2X");
        
        // Money bag emoji/icon
        var moneyBag = comp.layers.addText("💰");
        moneyBag.name = "MoneyBag";
        
        var textProp = moneyBag.property("Source Text");
        var textDoc = textProp.value;
        textDoc.fontSize = 120;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        moneyBag.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45 + 180]);
        
        // Bounce animation
        moneyBag.transform.scale.setValueAtTime(time + 0.1, [0, 0]);
        moneyBag.transform.scale.setValueAtTime(time + 0.3, [130, 130]);
        moneyBag.transform.scale.setValueAtTime(time + 0.45, [100, 100]);
        moneyBag.transform.scale.setValueAtTime(time + 0.55, [110, 110]);
        moneyBag.transform.scale.setValueAtTime(time + 0.65, [100, 100]);
        
        moneyBag.transform.opacity.setValueAtTime(time + 0.1, 0);
        moneyBag.transform.opacity.setValueAtTime(time + 0.2, 100);
        moneyBag.transform.opacity.setValueAtTime(time + CONFIG.timing.celebrationDuration - 0.2, 100);
        moneyBag.transform.opacity.setValueAtTime(time + CONFIG.timing.celebrationDuration, 0);
        
        moneyBag.inPoint = time;
        moneyBag.outPoint = time + CONFIG.timing.celebrationDuration;
        
        // Full screen confetti
        createConfettiSystem(comp, time, "high");
        
        return twoX;
    }
    
    function createCloseButton(comp) {
        // Close trade button
        var btnGroup = comp.layers.addShape();
        btnGroup.name = "Close_Button";
        
        var contents = btnGroup.property("Contents");
        
        // Button background
        var rect = contents.addProperty("ADBE Vector Shape - Rect");
        rect.property("Size").setValue([900, 80]);
        rect.property("Roundness").setValue(40);
        
        var stroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        stroke.property("Color").setValue(CONFIG.colors.profit);
        stroke.property("Stroke Width").setValue(3);
        
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue([0.1, 0.15, 0.1]);
        fill.property("Opacity").setValue(90);
        
        btnGroup.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.78]);
        
        // Button text
        var btnText = comp.layers.addText("✕ CLOSE FOR +$127.50");
        btnText.name = "Close_Button_Text";
        
        var textProp = btnText.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Bold";
        textDoc.fontSize = 32;
        textDoc.fillColor = CONFIG.colors.white;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        btnText.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.78 + 12]);
        
        // Expression to update text based on PnL
        textProp.expression =
            "var pnlLayer = thisComp.layer('PnL_Counter');\n" +
            "var pnl = pnlLayer.effect('PnL Value')('Slider');\n" +
            "var returnAmount = 50 + pnl;\n" +
            "'✕ CLOSE FOR +$' + pnl.toFixed(2) + ' (return $' + returnAmount.toFixed(2) + ')'";
        
        // Animate in at appropriate time
        btnGroup.transform.opacity.setValueAtTime(8, 0);
        btnGroup.transform.opacity.setValueAtTime(8.5, 100);
        
        btnText.transform.opacity.setValueAtTime(8, 0);
        btnText.transform.opacity.setValueAtTime(8.5, 100);
        
        return btnGroup;
    }
    
    function createSliderAnimation(comp) {
        // Animated bet slider
        var sliderGroup = comp.layers.addShape();
        sliderGroup.name = "Bet_Slider";
        
        var contents = sliderGroup.property("Contents");
        
        // Track
        var track = contents.addProperty("ADBE Vector Shape - Rect");
        track.property("Size").setValue([700, 8]);
        track.property("Roundness").setValue(4);
        
        var trackFill = contents.addProperty("ADBE Vector Graphic - Fill");
        trackFill.property("Color").setValue([0.3, 0.3, 0.35]);
        
        sliderGroup.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.88]);
        
        // Knob
        var knob = comp.layers.addShape();
        knob.name = "Slider_Knob";
        
        var knobContents = knob.property("Contents");
        var knobCircle = knobContents.addProperty("ADBE Vector Shape - Ellipse");
        knobCircle.property("Size").setValue([40, 40]);
        
        var knobFill = knobContents.addProperty("ADBE Vector Graphic - Fill");
        knobFill.property("Color").setValue([1, 1, 1]);
        
        // Animate knob sliding
        var startX = CONFIG.comp.width/2 - 320;
        var endX = CONFIG.comp.width/2 + 320;
        
        knob.transform.position.setValueAtTime(0, [startX, CONFIG.comp.height * 0.88]);
        knob.transform.position.setValueAtTime(0.8, [endX, CONFIG.comp.height * 0.88]);
        knob.transform.position.setValueAtTime(1.5, [CONFIG.comp.width/2, CONFIG.comp.height * 0.88]);
        
        setKeyframeEasing(knob.transform.position, 1, "easeOutExpo");
        setKeyframeEasing(knob.transform.position, 2, "easeOutExpo");
        setKeyframeEasing(knob.transform.position, 3, "easeOutExpo");
        
        // Bet amount text
        var betAmount = comp.layers.addText("$50");
        betAmount.name = "Bet_Amount";
        
        var textProp = betAmount.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Bold";
        textDoc.fontSize = 48;
        textDoc.fillColor = CONFIG.colors.white;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        betAmount.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.88 - 60]);
        
        // Animate bet amount
        var slider = betAmount.property("Effects").addProperty("ADBE Slider Control");
        slider.name = "Bet Value";
        
        slider.property("Slider").setValueAtTime(0, 1);
        slider.property("Slider").setValueAtTime(0.8, 500);
        slider.property("Slider").setValueAtTime(1.5, 50);
        
        textProp.expression =
            "var val = Math.round(effect('Bet Value')('Slider'));\n" +
            "'$' + val";
        
        // Hide after intro
        sliderGroup.outPoint = 2;
        knob.outPoint = 2;
        betAmount.outPoint = 2;
        
        return sliderGroup;
    }
    
    function createHitOneButton(comp) {
        // Main HIT ONE circular button
        var btnGroup = comp.layers.addShape();
        btnGroup.name = "HitOne_Button";
        
        var contents = btnGroup.property("Contents");
        
        // Outer glow ring
        var glowRing = contents.addProperty("ADBE Vector Shape - Ellipse");
        glowRing.property("Size").setValue([220, 220]);
        var glowStroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        glowStroke.property("Color").setValue(CONFIG.colors.milestone);
        glowStroke.property("Stroke Width").setValue(4);
        glowStroke.property("Opacity").setValue(60);
        
        // Main button
        var mainBtn = contents.addProperty("ADBE Vector Shape - Ellipse");
        mainBtn.property("Size").setValue([180, 180]);
        var btnFill = contents.addProperty("ADBE Vector Graphic - Fill");
        btnFill.property("Color").setValue(CONFIG.colors.milestone); // Gold/yellow
        
        btnGroup.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.90]);
        
        // Pulsing animation
        btnGroup.transform.scale.expression =
            "freq = 1;\n" +
            "amp = 5;\n" +
            "base = 100;\n" +
            "s = base + Math.sin(time * Math.PI * freq) * amp;\n" +
            "[s, s]";
        
        // HIT ONE text
        var btnText = comp.layers.addText("HIT ONE");
        btnText.name = "HitOne_Button_Text";
        
        var textProp = btnText.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Heavy";
        textDoc.fontSize = 28;
        textDoc.fillColor = [0.1, 0.1, 0.1];
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        btnText.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.90 + 10]);
        
        // Show only at start
        btnGroup.outPoint = 2;
        btnText.outPoint = 2;
        
        // Press animation
        btnGroup.transform.scale.setValueAtTime(1.7, [100, 100]);
        btnGroup.transform.scale.setValueAtTime(1.8, [95, 95]);
        btnGroup.transform.scale.setValueAtTime(1.9, [100, 100]);
        
        return btnGroup;
    }
    
    function createBalanceDisplay(comp) {
        // Balance display
        var balanceLabel = comp.layers.addText("BALANCE");
        balanceLabel.name = "Balance_Label";
        
        var labelProp = balanceLabel.property("Source Text");
        var labelDoc = labelProp.value;
        labelDoc.font = "SF Pro Display Medium";
        labelDoc.fontSize = 18;
        labelDoc.fillColor = [0.5, 0.5, 0.55];
        labelDoc.justification = ParagraphJustification.LEFT_JUSTIFY;
        labelProp.setValue(labelDoc);
        
        balanceLabel.transform.position.setValue([CONFIG.comp.width/2 - 400, CONFIG.comp.height * 0.45 + 250]);
        
        var balanceValue = comp.layers.addText("$5,000.00");
        balanceValue.name = "Balance_Value";
        
        var valueProp = balanceValue.property("Source Text");
        var valueDoc = valueProp.value;
        valueDoc.font = "SF Pro Display Bold";
        valueDoc.fontSize = 28;
        valueDoc.fillColor = CONFIG.colors.white;
        valueDoc.justification = ParagraphJustification.LEFT_JUSTIFY;
        valueProp.setValue(valueDoc);
        
        balanceValue.transform.position.setValue([CONFIG.comp.width/2 - 400, CONFIG.comp.height * 0.45 + 280]);
        
        return balanceLabel;
    }
    
    function createPositionDisplay(comp) {
        // Position display
        var posLabel = comp.layers.addText("POSITION");
        posLabel.name = "Position_Label";
        
        var labelProp = posLabel.property("Source Text");
        var labelDoc = labelProp.value;
        labelDoc.font = "SF Pro Display Medium";
        labelDoc.fontSize = 18;
        labelDoc.fillColor = [0.5, 0.5, 0.55];
        labelDoc.justification = ParagraphJustification.RIGHT_JUSTIFY;
        labelProp.setValue(labelDoc);
        
        posLabel.transform.position.setValue([CONFIG.comp.width/2 + 400, CONFIG.comp.height * 0.45 + 250]);
        
        var posValue = comp.layers.addText("$50.00");
        posValue.name = "Position_Value";
        
        var valueProp = posValue.property("Source Text");
        var valueDoc = valueProp.value;
        valueDoc.font = "SF Pro Display Bold";
        valueDoc.fontSize = 28;
        valueDoc.fillColor = CONFIG.colors.white;
        valueDoc.justification = ParagraphJustification.RIGHT_JUSTIFY;
        valueProp.setValue(valueDoc);
        
        posValue.transform.position.setValue([CONFIG.comp.width/2 + 400, CONFIG.comp.height * 0.45 + 280]);
        
        return posLabel;
    }
    
    function createLiveIndicator(comp) {
        // LIVE pill with pulsing red dot
        var liveGroup = comp.layers.addShape();
        liveGroup.name = "Live_Indicator";
        
        var contents = liveGroup.property("Contents");
        
        // Pill background
        var pill = contents.addProperty("ADBE Vector Shape - Rect");
        pill.property("Size").setValue([80, 32]);
        pill.property("Roundness").setValue(16);
        
        var pillFill = contents.addProperty("ADBE Vector Graphic - Fill");
        pillFill.property("Color").setValue([0.15, 0.15, 0.18]);
        
        // Red dot
        var dotGroup = contents.addProperty("ADBE Vector Group");
        dotGroup.name = "RedDot";
        var dot = dotGroup.property("Contents").addProperty("ADBE Vector Shape - Ellipse");
        dot.property("Size").setValue([10, 10]);
        var dotFill = dotGroup.property("Contents").addProperty("ADBE Vector Graphic - Fill");
        dotFill.property("Color").setValue([0.9, 0.2, 0.2]);
        dotGroup.property("Transform").property("Position").setValue([-25, 0]);
        
        liveGroup.transform.position.setValue([CONFIG.comp.width/2 + 400, CONFIG.comp.height * 0.45 - 220]);
        
        // Pulsing red dot
        var dotScale = dotGroup.property("Transform").property("Scale");
        dotScale.expression =
            "freq = 2;\n" +
            "amp = 20;\n" +
            "base = 100;\n" +
            "s = base + Math.sin(time * Math.PI * freq) * amp;\n" +
            "[s, s]";
        
        // LIVE text
        var liveText = comp.layers.addText("LIVE");
        liveText.name = "Live_Text";
        
        var textProp = liveText.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Bold";
        textDoc.fontSize = 14;
        textDoc.fillColor = CONFIG.colors.white;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        liveText.transform.position.setValue([CONFIG.comp.width/2 + 415, CONFIG.comp.height * 0.45 - 215]);
        
        // Only show during active trade
        liveGroup.inPoint = 2;
        liveText.inPoint = 2;
        
        return liveGroup;
    }
    
    function createScreenShake(comp, time, intensity) {
        // Create subtle screen shake at celebration moments
        // Apply to a null that parents all layers (or use wiggle expression)
        
        // For simplicity, we'll add expressions to main layers
        // This function can be called to note where shakes should occur
        return {time: time, intensity: intensity};
    }
    
    // ============================================
    // MAIN BUILD FUNCTION
    // ============================================
    
    function buildHypeVideo() {
        app.beginUndoGroup("Create HIT ONE Hype Video");
        
        try {
            // Create main composition
            var comp = app.project.items.addComp(
                CONFIG.comp.name,
                CONFIG.comp.width,
                CONFIG.comp.height,
                1,
                CONFIG.comp.duration,
                CONFIG.comp.fps
            );
            
            // Set background color
            comp.bgColor = CONFIG.comp.bgColor;
            
            // ========== BUILD LAYERS (back to front) ==========
            
            // Background
            var bg = createGradientBackground(comp);
            
            // Trade card and glow
            var card = createTradeCard(comp);
            var glow = createCardGlow(comp, card);
            
            // Chart elements
            var chart = createChartLine(comp);
            var entryDot = createEntryDot(comp);
            var endDot = createEndpointDot(comp);
            
            // Info displays
            var balance = createBalanceDisplay(comp);
            var position = createPositionDisplay(comp);
            
            // Status and live indicators
            var status = createStatusIndicator(comp);
            var live = createLiveIndicator(comp);
            
            // Main P&L counter
            var pnl = createPnLCounter(comp);
            var percent = createPercentIndicator(comp);
            
            // Controls (intro only)
            var slider = createSliderAnimation(comp);
            var hitBtn = createHitOneButton(comp);
            
            // Close button (appears later)
            var closeBtn = createCloseButton(comp);
            
            // ========== CELEBRATION EFFECTS ==========
            
            // 25% celebration
            createMilestoneText(comp, "+25%", CONFIG.beats[3].time, "normal");
            createConfettiSystem(comp, CONFIG.beats[3].time, "normal");
            
            // 50% celebration with fire
            var fifty = createMilestoneText(comp, "+50%", CONFIG.beats[5].time, "normal");
            var fire = comp.layers.addText("🔥");
            fire.name = "Fire_Emoji";
            var fireProp = fire.property("Source Text");
            var fireDoc = fireProp.value;
            fireDoc.fontSize = 100;
            fireProp.setValue(fireDoc);
            fire.transform.position.setValue([CONFIG.comp.width/2, CONFIG.comp.height * 0.45 + 120]);
            fire.transform.scale.setValueAtTime(CONFIG.beats[5].time, [0, 0]);
            fire.transform.scale.setValueAtTime(CONFIG.beats[5].time + 0.2, [120, 120]);
            fire.transform.scale.setValueAtTime(CONFIG.beats[5].time + 0.35, [100, 100]);
            fire.inPoint = CONFIG.beats[5].time;
            fire.outPoint = CONFIG.beats[5].time + CONFIG.timing.celebrationDuration;
            createConfettiSystem(comp, CONFIG.beats[5].time, "high");
            
            // Buying overlay
            createBuyingOverlay(comp, CONFIG.beats[7].time);
            
            // 2X celebration
            create2XCelebration(comp, CONFIG.beats[9].time);
            
            // ========== ADD AUDIO MARKERS ==========
            
            for (var i = 0; i < CONFIG.beats.length; i++) {
                var beat = CONFIG.beats[i];
                if (beat.celebration) {
                    var marker = new MarkerValue(beat.celebration);
                    comp.markerProperty.setValueAtTime(beat.time, marker);
                }
            }
            
            alert("HIT ONE Hype Video created successfully!\n\n" +
                  "Composition: " + CONFIG.comp.name + "\n" +
                  "Duration: " + CONFIG.comp.duration + " seconds\n" +
                  "Size: " + CONFIG.comp.width + " x " + CONFIG.comp.height + "\n\n" +
                  "Tips:\n" +
                  "- Import your Figma assets and replace shape layers\n" +
                  "- Markers indicate celebration timing for audio sync\n" +
                  "- Adjust CONFIG.beats[] for different trade values\n" +
                  "- Add CC Particle World for enhanced confetti");
            
        } catch(e) {
            alert("Error creating composition:\n" + e.toString());
        }
        
        app.endUndoGroup();
    }
    
    // ============================================
    // RUN SCRIPT
    // ============================================
    
    buildHypeVideo();
    
})();

