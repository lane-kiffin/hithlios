/*
 * TRADING ANIMATIONS - After Effects JSX Script
 * ==============================================
 * Specialized animations for trading UI elements:
 * - Animated number counters with currency formatting
 * - Dynamic chart lines that respond to P&L
 * - Slider interactions
 * - Button states and transitions
 * - Live indicator effects
 */

(function() {
    
    // ============================================
    // CONFIGURATION
    // ============================================
    
    var TRADING_CONFIG = {
        // P&L progression for a typical winning trade
        pnlBeats: [
            { time: 0.0,  value: 0 },
            { time: 2.0,  value: 0 },
            { time: 3.5,  value: 31.87 },
            { time: 5.0,  value: 31.87 },
            { time: 6.5,  value: 63.75 },
            { time: 8.0,  value: 63.75 },
            { time: 9.5,  value: 95.63 },
            { time: 10.5, value: 95.63 },
            { time: 12.0, value: 127.50 },
            { time: 14.0, value: 127.50 }
        ],
        
        colors: {
            profit: [0.2, 0.9, 0.4],
            loss: [0.9, 0.2, 0.2],
            neutral: [1, 1, 1],
            gold: [1.0, 0.85, 0.2],
            dimmed: [0.5, 0.5, 0.55]
        },
        
        fonts: {
            heavy: "SF Pro Display Heavy",
            bold: "SF Pro Display Bold",
            semibold: "SF Pro Display Semibold",
            medium: "SF Pro Display Medium",
            regular: "SF Pro Display"
        }
    };
    
    // ============================================
    // NUMBER COUNTER ANIMATIONS
    // ============================================
    
    function createPnLCounter(comp, options) {
        /*
         * Creates an animated P&L counter with expression-driven updates
         * 
         * options: {
         *   position: [x, y],
         *   fontSize: number,
         *   beats: array of {time, value},
         *   prefix: string (default "+$"),
         *   decimals: number (default 2)
         * }
         */
        
        var opts = {
            position: options.position || [comp.width / 2, comp.height * 0.45],
            fontSize: options.fontSize || 120,
            beats: options.beats || TRADING_CONFIG.pnlBeats,
            prefix: options.prefix !== undefined ? options.prefix : "+$",
            decimals: options.decimals !== undefined ? options.decimals : 2
        };
        
        var textLayer = comp.layers.addText(opts.prefix + "0.00");
        textLayer.name = "PnL_Counter";
        
        var textProp = textLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = TRADING_CONFIG.fonts.heavy;
        textDoc.fontSize = opts.fontSize;
        textDoc.fillColor = TRADING_CONFIG.colors.neutral;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textDoc.tracking = -20;
        textProp.setValue(textDoc);
        
        textLayer.transform.position.setValue(opts.position);
        
        // Add slider control for value
        var slider = textLayer.property("Effects").addProperty("ADBE Slider Control");
        slider.name = "PnL Value";
        
        // Keyframe the slider
        var sliderProp = slider.property("Slider");
        for (var i = 0; i < opts.beats.length; i++) {
            sliderProp.setValueAtTime(opts.beats[i].time, opts.beats[i].value);
        }
        
        // Apply easing to keyframes
        for (var j = 2; j <= sliderProp.numKeys; j++) {
            var easeIn = new KeyframeEase(0.1, 100);
            var easeOut = new KeyframeEase(0.9, 20);
            try {
                sliderProp.setTemporalEaseAtKey(j, [easeIn], [easeOut]);
            } catch(e) {}
        }
        
        // Expression for formatting
        textProp.expression = 
            "var val = effect('PnL Value')('Slider');\n" +
            "var prefix = val >= 0 ? '" + opts.prefix + "' : '-$';\n" +
            "var formatted = Math.abs(val).toFixed(" + opts.decimals + ");\n" +
            "prefix + formatted;";
        
        // Dynamic color based on value
        textLayer.property("Effects").addProperty("ADBE Fill");
        var fillEffect = textLayer.property("Effects").property("Fill");
        fillEffect.property("Color").expression =
            "var val = thisLayer.effect('PnL Value')('Slider');\n" +
            "if (val > 0) {\n" +
            "  [" + TRADING_CONFIG.colors.profit.join(",") + "];\n" +
            "} else if (val < 0) {\n" +
            "  [" + TRADING_CONFIG.colors.loss.join(",") + "];\n" +
            "} else {\n" +
            "  [" + TRADING_CONFIG.colors.neutral.join(",") + "];\n" +
            "}";
        
        return textLayer;
    }
    
    function createPercentageIndicator(comp, options) {
        /*
         * Creates percentage indicator (↑ 25%) tied to P&L
         * 
         * options: {
         *   position: [x, y],
         *   fontSize: number,
         *   baseAmount: number (bet amount for percentage calculation),
         *   pnlLayerName: string (layer to reference for value)
         * }
         */
        
        var opts = {
            position: options.position || [comp.width / 2, comp.height * 0.45 + 70],
            fontSize: options.fontSize || 48,
            baseAmount: options.baseAmount || 50,
            pnlLayerName: options.pnlLayerName || "PnL_Counter"
        };
        
        var textLayer = comp.layers.addText("↑ 0%");
        textLayer.name = "Percent_Indicator";
        
        var textProp = textLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = TRADING_CONFIG.fonts.bold;
        textDoc.fontSize = opts.fontSize;
        textDoc.fillColor = TRADING_CONFIG.colors.profit;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        textLayer.transform.position.setValue(opts.position);
        
        // Expression to calculate and display percentage
        textProp.expression =
            "var pnlLayer = thisComp.layer('" + opts.pnlLayerName + "');\n" +
            "if (pnlLayer) {\n" +
            "  var pnl = pnlLayer.effect('PnL Value')('Slider');\n" +
            "  var base = " + opts.baseAmount + ";\n" +
            "  var percent = Math.round((pnl / base) * 100);\n" +
            "  var arrow = pnl >= 0 ? '↑' : '↓';\n" +
            "  arrow + ' ' + Math.abs(percent) + '%';\n" +
            "} else {\n" +
            "  '↑ 0%';\n" +
            "}";
        
        // Fade based on value
        textLayer.transform.opacity.expression =
            "var pnlLayer = thisComp.layer('" + opts.pnlLayerName + "');\n" +
            "if (pnlLayer) {\n" +
            "  var pnl = pnlLayer.effect('PnL Value')('Slider');\n" +
            "  pnl != 0 ? 100 : 0;\n" +
            "} else { 0; }";
        
        return textLayer;
    }
    
    function createBalanceCounter(comp, options) {
        /*
         * Balance display with optional animation
         * 
         * options: {
         *   position: [x, y],
         *   initialValue: number,
         *   finalValue: number,
         *   changeTime: number
         * }
         */
        
        var opts = {
            position: options.position || [comp.width / 2 - 350, comp.height * 0.45 + 260],
            initialValue: options.initialValue || 5000,
            finalValue: options.finalValue || 5000,
            changeTime: options.changeTime || null
        };
        
        // Label
        var labelLayer = comp.layers.addText("BALANCE");
        labelLayer.name = "Balance_Label";
        
        var labelProp = labelLayer.property("Source Text");
        var labelDoc = labelProp.value;
        labelDoc.font = TRADING_CONFIG.fonts.medium;
        labelDoc.fontSize = 16;
        labelDoc.fillColor = TRADING_CONFIG.colors.dimmed;
        labelDoc.justification = ParagraphJustification.LEFT_JUSTIFY;
        labelDoc.tracking = 100;
        labelProp.setValue(labelDoc);
        
        labelLayer.transform.position.setValue([opts.position[0], opts.position[1] - 30]);
        
        // Value
        var valueLayer = comp.layers.addText("$" + opts.initialValue.toLocaleString());
        valueLayer.name = "Balance_Value";
        
        var valueProp = valueLayer.property("Source Text");
        var valueDoc = valueProp.value;
        valueDoc.font = TRADING_CONFIG.fonts.bold;
        valueDoc.fontSize = 32;
        valueDoc.fillColor = TRADING_CONFIG.colors.neutral;
        valueDoc.justification = ParagraphJustification.LEFT_JUSTIFY;
        valueProp.setValue(valueDoc);
        
        valueLayer.transform.position.setValue(opts.position);
        
        // Add slider for animated value
        if (opts.changeTime !== null) {
            var slider = valueLayer.property("Effects").addProperty("ADBE Slider Control");
            slider.name = "Balance";
            
            slider.property("Slider").setValueAtTime(0, opts.initialValue);
            slider.property("Slider").setValueAtTime(opts.changeTime, opts.finalValue);
            
            valueProp.expression =
                "var val = effect('Balance')('Slider');\n" +
                "'$' + val.toFixed(2).replace(/\\B(?=(\\d{3})+(?!\\d))/g, ',');";
        }
        
        return { label: labelLayer, value: valueLayer };
    }
    
    // ============================================
    // CHART ANIMATIONS
    // ============================================
    
    function createAnimatedChart(comp, options) {
        /*
         * Creates an animated price chart that follows P&L
         * 
         * options: {
         *   position: [x, y],
         *   width: number,
         *   height: number,
         *   pnlLayerName: string,
         *   maxPnl: number
         * }
         */
        
        var opts = {
            position: options.position || [comp.width / 2, comp.height * 0.45 + 160],
            width: options.width || 800,
            height: options.height || 120,
            pnlLayerName: options.pnlLayerName || "PnL_Counter",
            maxPnl: options.maxPnl || 127.5
        };
        
        // Chart container
        var chartGroup = comp.layers.addShape();
        chartGroup.name = "Price_Chart";
        
        var contents = chartGroup.property("Contents");
        
        // Grid lines
        var gridGroup = contents.addProperty("ADBE Vector Group");
        gridGroup.name = "Grid";
        
        for (var i = 0; i < 5; i++) {
            var gridRect = gridGroup.property("Contents").addProperty("ADBE Vector Shape - Rect");
            gridRect.property("Size").setValue([opts.width, 1]);
            gridRect.property("Position").setValue([0, -opts.height/2 + (i * opts.height/4)]);
        }
        
        var gridFill = gridGroup.property("Contents").addProperty("ADBE Vector Graphic - Fill");
        gridFill.property("Color").setValue([0.3, 0.4, 0.35]);
        gridFill.property("Opacity").setValue(25);
        
        // Main price line
        var lineGroup = contents.addProperty("ADBE Vector Group");
        lineGroup.name = "PriceLine";
        
        var linePath = lineGroup.property("Contents").addProperty("ADBE Vector Shape - Group");
        var lineStroke = lineGroup.property("Contents").addProperty("ADBE Vector Graphic - Stroke");
        lineStroke.property("Color").setValue(TRADING_CONFIG.colors.profit);
        lineStroke.property("Stroke Width").setValue(4);
        lineStroke.property("Line Cap").setValue(2);
        lineStroke.property("Line Join").setValue(2);
        
        chartGroup.transform.position.setValue(opts.position);
        
        // Animate path based on P&L
        linePath.property("Path").expression =
            "var pnlLayer = thisComp.layer('" + opts.pnlLayerName + "');\n" +
            "var pnl = pnlLayer ? pnlLayer.effect('PnL Value')('Slider') : 0;\n" +
            "var maxPnl = " + opts.maxPnl + ";\n" +
            "var w = " + opts.width + ";\n" +
            "var h = " + opts.height + ";\n" +
            "\n" +
            "var heightRatio = pnl / maxPnl;\n" +
            "var startY = h/4;\n" +
            "var endY = h/4 - (h * heightRatio * 0.8);\n" +
            "\n" +
            "// Create smooth curve\n" +
            "var points = [];\n" +
            "var numPoints = 20;\n" +
            "for (var i = 0; i <= numPoints; i++) {\n" +
            "  var t = i / numPoints;\n" +
            "  var x = -w/2 + (w * t);\n" +
            "  var y = startY + (endY - startY) * ease(t) + Math.sin(t * Math.PI * 3) * 5;\n" +
            "  points.push([x, y]);\n" +
            "}\n" +
            "\n" +
            "function ease(t) {\n" +
            "  return t < 0.5 ? 2*t*t : 1 - Math.pow(-2*t + 2, 2) / 2;\n" +
            "}\n" +
            "\n" +
            "createPath(points, [], [], false);";
        
        // Add trim paths for line reveal
        var trim = lineGroup.property("Contents").addProperty("ADBE Vector Filter - Trim");
        trim.property("End").setValueAtTime(0, 0);
        trim.property("End").setValueAtTime(4, 100);
        
        return chartGroup;
    }
    
    function createEntryPoint(comp, options) {
        /*
         * Entry point marker on chart
         */
        
        var opts = {
            position: options.position || [comp.width / 2 - 350, comp.height * 0.45 + 185]
        };
        
        var dot = comp.layers.addShape();
        dot.name = "Entry_Point";
        
        var contents = dot.property("Contents");
        
        // Outer pulse ring
        var ring = contents.addProperty("ADBE Vector Shape - Ellipse");
        ring.property("Size").setValue([32, 32]);
        var ringStroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        ringStroke.property("Color").setValue(TRADING_CONFIG.colors.profit);
        ringStroke.property("Stroke Width").setValue(2);
        ringStroke.property("Opacity").setValue(50);
        
        // Inner dot
        var innerDot = contents.addProperty("ADBE Vector Shape - Ellipse");
        innerDot.property("Size").setValue([16, 16]);
        var innerFill = contents.addProperty("ADBE Vector Graphic - Fill");
        innerFill.property("Color").setValue(TRADING_CONFIG.colors.neutral);
        
        dot.transform.position.setValue(opts.position);
        
        // Pulsing animation
        dot.transform.scale.expression =
            "var freq = 1.5;\n" +
            "var amp = 8;\n" +
            "var s = 100 + Math.sin(time * Math.PI * freq) * amp;\n" +
            "[s, s]";
        
        // Entry label
        var label = comp.layers.addText("ENTRY");
        label.name = "Entry_Label";
        
        var labelProp = label.property("Source Text");
        var labelDoc = labelProp.value;
        labelDoc.font = TRADING_CONFIG.fonts.medium;
        labelDoc.fontSize = 12;
        labelDoc.fillColor = TRADING_CONFIG.colors.dimmed;
        labelDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        labelDoc.tracking = 80;
        labelProp.setValue(labelDoc);
        
        label.transform.position.setValue([opts.position[0], opts.position[1] + 30]);
        
        return { dot: dot, label: label };
    }
    
    // ============================================
    // SLIDER ANIMATIONS
    // ============================================
    
    function createBetSlider(comp, options) {
        /*
         * Animated bet amount slider
         * 
         * options: {
         *   position: [x, y],
         *   width: number,
         *   minValue: number,
         *   maxValue: number,
         *   animations: array of {time, value}
         * }
         */
        
        var opts = {
            position: options.position || [comp.width / 2, comp.height * 0.85],
            width: options.width || 700,
            minValue: options.minValue || 1,
            maxValue: options.maxValue || 500,
            animations: options.animations || [
                { time: 0, value: 1 },
                { time: 0.8, value: 500 },
                { time: 1.5, value: 50 }
            ]
        };
        
        // Track
        var track = comp.layers.addShape();
        track.name = "Slider_Track";
        
        var trackContents = track.property("Contents");
        var trackRect = trackContents.addProperty("ADBE Vector Shape - Rect");
        trackRect.property("Size").setValue([opts.width, 6]);
        trackRect.property("Roundness").setValue(3);
        
        var trackFill = trackContents.addProperty("ADBE Vector Graphic - Fill");
        trackFill.property("Color").setValue([0.25, 0.25, 0.28]);
        
        track.transform.position.setValue(opts.position);
        
        // Filled portion
        var filledTrack = comp.layers.addShape();
        filledTrack.name = "Slider_Fill";
        
        var fillContents = filledTrack.property("Contents");
        var fillRect = fillContents.addProperty("ADBE Vector Shape - Rect");
        fillRect.property("Size").setValue([opts.width, 6]);
        fillRect.property("Roundness").setValue(3);
        
        var fillColor = fillContents.addProperty("ADBE Vector Graphic - Fill");
        fillColor.property("Color").setValue(TRADING_CONFIG.colors.profit);
        
        filledTrack.transform.position.setValue(opts.position);
        filledTrack.transform.anchorPoint.setValue([opts.width / 2, 0]);
        
        // Slider control for value
        var slider = track.property("Effects").addProperty("ADBE Slider Control");
        slider.name = "Bet Value";
        
        // Animate slider
        var sliderProp = slider.property("Slider");
        for (var i = 0; i < opts.animations.length; i++) {
            sliderProp.setValueAtTime(opts.animations[i].time, opts.animations[i].value);
        }
        
        // Scale fill based on value
        filledTrack.transform.scale.expression =
            "var track = thisComp.layer('Slider_Track');\n" +
            "var val = track.effect('Bet Value')('Slider');\n" +
            "var min = " + opts.minValue + ";\n" +
            "var max = " + opts.maxValue + ";\n" +
            "var percent = (val - min) / (max - min) * 100;\n" +
            "[percent, 100]";
        
        // Knob
        var knob = comp.layers.addShape();
        knob.name = "Slider_Knob";
        
        var knobContents = knob.property("Contents");
        
        // Glow
        var knobGlow = knobContents.addProperty("ADBE Vector Shape - Ellipse");
        knobGlow.property("Size").setValue([44, 44]);
        var glowFill = knobContents.addProperty("ADBE Vector Graphic - Fill");
        glowFill.property("Color").setValue(TRADING_CONFIG.colors.neutral);
        glowFill.property("Opacity").setValue(20);
        
        // Core
        var knobCore = knobContents.addProperty("ADBE Vector Shape - Ellipse");
        knobCore.property("Size").setValue([28, 28]);
        var coreFill = knobContents.addProperty("ADBE Vector Graphic - Fill");
        coreFill.property("Color").setValue(TRADING_CONFIG.colors.neutral);
        
        // Knob position follows value
        var startX = opts.position[0] - opts.width / 2;
        var endX = opts.position[0] + opts.width / 2;
        
        knob.transform.position.expression =
            "var track = thisComp.layer('Slider_Track');\n" +
            "var val = track.effect('Bet Value')('Slider');\n" +
            "var min = " + opts.minValue + ";\n" +
            "var max = " + opts.maxValue + ";\n" +
            "var percent = (val - min) / (max - min);\n" +
            "var startX = " + startX + ";\n" +
            "var endX = " + endX + ";\n" +
            "var x = startX + (endX - startX) * percent;\n" +
            "[x, " + opts.position[1] + "]";
        
        // Bet amount display
        var betText = comp.layers.addText("$50");
        betText.name = "Bet_Amount_Text";
        
        var betProp = betText.property("Source Text");
        var betDoc = betProp.value;
        betDoc.font = TRADING_CONFIG.fonts.bold;
        betDoc.fontSize = 48;
        betDoc.fillColor = TRADING_CONFIG.colors.neutral;
        betDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        betProp.setValue(betDoc);
        
        betText.transform.position.setValue([opts.position[0], opts.position[1] - 50]);
        
        betProp.expression =
            "var track = thisComp.layer('Slider_Track');\n" +
            "var val = Math.round(track.effect('Bet Value')('Slider'));\n" +
            "'$' + val;";
        
        return { track: track, fill: filledTrack, knob: knob, text: betText };
    }
    
    // ============================================
    // BUTTON ANIMATIONS
    // ============================================
    
    function createActionButton(comp, options) {
        /*
         * Creates animated action button (Add Position, Reduce, etc.)
         * 
         * options: {
         *   text: string,
         *   position: [x, y],
         *   color: "green" | "red",
         *   width: number,
         *   animateAt: number (time to animate in)
         * }
         */
        
        var opts = {
            text: options.text || "+ $50.00",
            position: options.position || [comp.width / 2, comp.height * 0.65],
            color: options.color || "green",
            width: options.width || 200,
            animateAt: options.animateAt || 0
        };
        
        var btnColor = opts.color === "green" 
            ? TRADING_CONFIG.colors.profit 
            : TRADING_CONFIG.colors.loss;
        
        var btn = comp.layers.addShape();
        btn.name = "Button_" + opts.text.replace(/[^a-zA-Z0-9]/g, "");
        
        var contents = btn.property("Contents");
        
        // Button background
        var bg = contents.addProperty("ADBE Vector Shape - Rect");
        bg.property("Size").setValue([opts.width, 56]);
        bg.property("Roundness").setValue(28);
        
        var bgFill = contents.addProperty("ADBE Vector Graphic - Fill");
        bgFill.property("Color").setValue(btnColor);
        
        btn.transform.position.setValue(opts.position);
        
        // Button text
        var btnText = comp.layers.addText(opts.text);
        btnText.name = btn.name + "_Text";
        
        var textProp = btnText.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = TRADING_CONFIG.fonts.bold;
        textDoc.fontSize = 24;
        textDoc.fillColor = opts.color === "green" ? [0.05, 0.1, 0.05] : [0.15, 0.05, 0.05];
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        btnText.transform.position.setValue([opts.position[0], opts.position[1] + 8]);
        
        // Animate in
        if (opts.animateAt > 0) {
            btn.transform.scale.setValueAtTime(opts.animateAt, [0, 0]);
            btn.transform.scale.setValueAtTime(opts.animateAt + 0.15, [110, 110]);
            btn.transform.scale.setValueAtTime(opts.animateAt + 0.25, [100, 100]);
            
            btnText.transform.opacity.setValueAtTime(opts.animateAt, 0);
            btnText.transform.opacity.setValueAtTime(opts.animateAt + 0.2, 100);
        }
        
        return { button: btn, text: btnText };
    }
    
    function createCloseButton(comp, options) {
        /*
         * Creates the close trade button with dynamic P&L
         * 
         * options: {
         *   position: [x, y],
         *   pnlLayerName: string,
         *   baseStake: number,
         *   showAt: number
         * }
         */
        
        var opts = {
            position: options.position || [comp.width / 2, comp.height * 0.72],
            pnlLayerName: options.pnlLayerName || "PnL_Counter",
            baseStake: options.baseStake || 50,
            showAt: options.showAt || 8
        };
        
        var btn = comp.layers.addShape();
        btn.name = "Close_Button";
        
        var contents = btn.property("Contents");
        
        // Border
        var border = contents.addProperty("ADBE Vector Shape - Rect");
        border.property("Size").setValue([900, 70]);
        border.property("Roundness").setValue(35);
        
        var stroke = contents.addProperty("ADBE Vector Graphic - Stroke");
        stroke.property("Color").setValue(TRADING_CONFIG.colors.profit);
        stroke.property("Stroke Width").setValue(2);
        
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue([0.08, 0.12, 0.08]);
        
        btn.transform.position.setValue(opts.position);
        
        // Button text
        var btnText = comp.layers.addText("✕ CLOSE FOR +$0.00");
        btnText.name = "Close_Button_Text";
        
        var textProp = btnText.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = TRADING_CONFIG.fonts.bold;
        textDoc.fontSize = 28;
        textDoc.fillColor = TRADING_CONFIG.colors.neutral;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        btnText.transform.position.setValue([opts.position[0], opts.position[1] + 10]);
        
        // Dynamic text
        textProp.expression =
            "var pnlLayer = thisComp.layer('" + opts.pnlLayerName + "');\n" +
            "var pnl = pnlLayer ? pnlLayer.effect('PnL Value')('Slider') : 0;\n" +
            "var returnAmt = " + opts.baseStake + " + pnl;\n" +
            "'✕ CLOSE FOR +$' + pnl.toFixed(2) + ' (return $' + returnAmt.toFixed(2) + ')';";
        
        // Animate in
        btn.transform.opacity.setValueAtTime(opts.showAt, 0);
        btn.transform.opacity.setValueAtTime(opts.showAt + 0.4, 100);
        
        btn.transform.position.setValueAtTime(opts.showAt, [opts.position[0], opts.position[1] + 30]);
        btn.transform.position.setValueAtTime(opts.showAt + 0.4, opts.position);
        
        btnText.transform.opacity.setValueAtTime(opts.showAt, 0);
        btnText.transform.opacity.setValueAtTime(opts.showAt + 0.4, 100);
        
        return { button: btn, text: btnText };
    }
    
    // ============================================
    // LIVE INDICATOR
    // ============================================
    
    function createLiveIndicator(comp, options) {
        /*
         * LIVE indicator with pulsing dot
         */
        
        var opts = {
            position: options.position || [comp.width / 2 + 380, comp.height * 0.45 - 210],
            showAt: options.showAt || 2
        };
        
        var pill = comp.layers.addShape();
        pill.name = "Live_Indicator";
        
        var contents = pill.property("Contents");
        
        // Pill background
        var bg = contents.addProperty("ADBE Vector Shape - Rect");
        bg.property("Size").setValue([80, 28]);
        bg.property("Roundness").setValue(14);
        
        var bgFill = contents.addProperty("ADBE Vector Graphic - Fill");
        bgFill.property("Color").setValue([0.12, 0.12, 0.15]);
        
        // Red dot
        var dotGroup = contents.addProperty("ADBE Vector Group");
        dotGroup.name = "Dot";
        var dot = dotGroup.property("Contents").addProperty("ADBE Vector Shape - Ellipse");
        dot.property("Size").setValue([8, 8]);
        var dotFill = dotGroup.property("Contents").addProperty("ADBE Vector Graphic - Fill");
        dotFill.property("Color").setValue(TRADING_CONFIG.colors.loss);
        dotGroup.property("Transform").property("Position").setValue([-25, 0]);
        
        pill.transform.position.setValue(opts.position);
        
        // Pulsing dot
        dotGroup.property("Transform").property("Scale").expression =
            "var freq = 2;\n" +
            "var amp = 30;\n" +
            "var s = 100 + Math.sin(time * Math.PI * freq) * amp;\n" +
            "[s, s]";
        
        // LIVE text
        var liveText = comp.layers.addText("LIVE");
        liveText.name = "Live_Text";
        
        var textProp = liveText.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = TRADING_CONFIG.fonts.bold;
        textDoc.fontSize = 12;
        textDoc.fillColor = TRADING_CONFIG.colors.neutral;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textDoc.tracking = 50;
        textProp.setValue(textDoc);
        
        liveText.transform.position.setValue([opts.position[0] + 12, opts.position[1] + 4]);
        
        // Show at specified time
        pill.inPoint = opts.showAt;
        liveText.inPoint = opts.showAt;
        
        return { pill: pill, text: liveText };
    }
    
    // ============================================
    // EXPORT TO GLOBAL
    // ============================================
    
    $.global.HitOneTrading = {
        config: TRADING_CONFIG,
        counters: {
            createPnL: createPnLCounter,
            createPercent: createPercentageIndicator,
            createBalance: createBalanceCounter
        },
        charts: {
            createChart: createAnimatedChart,
            createEntryPoint: createEntryPoint
        },
        controls: {
            createSlider: createBetSlider,
            createActionButton: createActionButton,
            createCloseButton: createCloseButton
        },
        indicators: {
            createLive: createLiveIndicator
        }
    };
    
    // ============================================
    // DEMO
    // ============================================
    
    function runDemo() {
        app.beginUndoGroup("Trading Animations Demo");
        
        try {
            var comp = app.project.items.addComp(
                "Trading_Animations_Demo",
                1920,
                1080,
                1,
                15,
                60
            );
            
            comp.bgColor = [0.05, 0.05, 0.08];
            
            // Create trading UI
            var pnl = createPnLCounter(comp, {});
            var percent = createPercentageIndicator(comp, {});
            var chart = createAnimatedChart(comp, {});
            var entry = createEntryPoint(comp, {});
            var balance = createBalanceCounter(comp, { changeTime: 13 });
            var live = createLiveIndicator(comp, {});
            var closeBtn = createCloseButton(comp, {});
            
            // Slider for intro
            var slider = createBetSlider(comp, {});
            slider.track.outPoint = 2;
            slider.fill.outPoint = 2;
            slider.knob.outPoint = 2;
            slider.text.outPoint = 2;
            
            alert("Trading Animations Demo created!\n\n" +
                  "Features:\n" +
                  "- Animated P&L counter with color changes\n" +
                  "- Dynamic percentage indicator\n" +
                  "- Chart line following P&L\n" +
                  "- Bet slider animation\n" +
                  "- Close button with dynamic values\n" +
                  "- LIVE indicator with pulsing dot\n\n" +
                  "Functions exported to:\n" +
                  "$.global.HitOneTrading");
            
        } catch(e) {
            alert("Error: " + e.toString());
        }
        
        app.endUndoGroup();
    }
    
    runDemo();
    
})();

