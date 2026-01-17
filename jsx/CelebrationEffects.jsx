/*
 * CELEBRATION EFFECTS - After Effects JSX Script
 * ===============================================
 * Reusable celebration and milestone effects for HIT ONE
 * 
 * Features:
 * - Confetti bursts (customizable colors, density)
 * - Milestone text slams (25%, 50%, 75%, 100%, 2X)
 * - Screen shake effects
 * - Emoji celebrations (🔥 💰 🎉)
 * - Glow pulses
 * - Particle trails
 */

(function() {
    
    // ============================================
    // CONFIGURATION
    // ============================================
    
    var CELEBRATION_CONFIG = {
        colors: {
            gold: [1.0, 0.85, 0.2],
            profit: [0.2, 0.9, 0.4],
            orange: [1.0, 0.5, 0.2],
            cyan: [0.3, 0.8, 1.0],
            pink: [1.0, 0.4, 0.6],
            white: [1.0, 1.0, 1.0],
            red: [0.9, 0.2, 0.2]
        },
        
        confetti: {
            lowDensity: 15,
            normalDensity: 25,
            highDensity: 40,
            maxDensity: 60
        },
        
        durations: {
            short: 0.5,
            normal: 0.8,
            long: 1.2,
            extended: 2.0
        }
    };
    
    // ============================================
    // CONFETTI SYSTEM
    // ============================================
    
    function createConfettiBurst(comp, options) {
        /*
         * options: {
         *   triggerTime: number (seconds),
         *   position: [x, y],
         *   density: "low" | "normal" | "high" | "max",
         *   colors: array of [r, g, b],
         *   spreadAngle: number (degrees, default 360),
         *   speed: number (default 500),
         *   duration: number (seconds),
         *   gravity: number (default 800)
         * }
         */
        
        var opts = {
            triggerTime: options.triggerTime || 0,
            position: options.position || [comp.width / 2, comp.height / 3],
            density: options.density || "normal",
            colors: options.colors || [
                CELEBRATION_CONFIG.colors.gold,
                CELEBRATION_CONFIG.colors.profit,
                CELEBRATION_CONFIG.colors.orange,
                CELEBRATION_CONFIG.colors.cyan,
                CELEBRATION_CONFIG.colors.pink
            ],
            spreadAngle: options.spreadAngle || 360,
            speed: options.speed || 500,
            duration: options.duration || 1.2,
            gravity: options.gravity || 800
        };
        
        // Get particle count
        var numParticles;
        switch(opts.density) {
            case "low": numParticles = CELEBRATION_CONFIG.confetti.lowDensity; break;
            case "high": numParticles = CELEBRATION_CONFIG.confetti.highDensity; break;
            case "max": numParticles = CELEBRATION_CONFIG.confetti.maxDensity; break;
            default: numParticles = CELEBRATION_CONFIG.confetti.normalDensity;
        }
        
        // Create null parent for organization
        var confettiNull = comp.layers.addNull();
        confettiNull.name = "Confetti_" + opts.triggerTime.toFixed(2);
        confettiNull.transform.position.setValue(opts.position);
        
        for (var i = 0; i < numParticles; i++) {
            var particle = comp.layers.addShape();
            particle.name = "Particle_" + i;
            particle.parent = confettiNull;
            
            var contents = particle.property("Contents");
            
            // Random shape: circle, rectangle, or diamond
            var shapeType = Math.floor(Math.random() * 3);
            
            if (shapeType === 0) {
                // Circle
                var circle = contents.addProperty("ADBE Vector Shape - Ellipse");
                var size = 6 + Math.random() * 10;
                circle.property("Size").setValue([size, size]);
            } else if (shapeType === 1) {
                // Rectangle (confetti strip)
                var rect = contents.addProperty("ADBE Vector Shape - Rect");
                rect.property("Size").setValue([4 + Math.random() * 4, 12 + Math.random() * 16]);
                rect.property("Roundness").setValue(2);
            } else {
                // Small star/diamond
                var star = contents.addProperty("ADBE Vector Shape - Star");
                star.property("Points").setValue(4);
                star.property("Outer Radius").setValue(4 + Math.random() * 6);
                star.property("Inner Radius").setValue(2 + Math.random() * 3);
            }
            
            // Random color from palette
            var fill = contents.addProperty("ADBE Vector Graphic - Fill");
            var colorIndex = Math.floor(Math.random() * opts.colors.length);
            fill.property("Color").setValue(opts.colors[colorIndex]);
            
            // Calculate trajectory
            var spreadRad = (opts.spreadAngle / 180) * Math.PI;
            var baseAngle = -Math.PI / 2; // Start upward
            var angle = baseAngle + (Math.random() - 0.5) * spreadRad;
            
            var speed = opts.speed * (0.5 + Math.random() * 0.5);
            var vx = Math.cos(angle) * speed;
            var vy = Math.sin(angle) * speed;
            
            // Animation keyframes
            var t = opts.triggerTime;
            var dur = opts.duration;
            
            // Position (with gravity)
            var startPos = [0, 0];
            var midPos = [vx * 0.4, vy * 0.4 + opts.gravity * 0.16 * 0.5];
            var endPos = [vx * dur * 0.7, vy * dur * 0.7 + opts.gravity * dur * dur * 0.5];
            
            particle.transform.position.setValueAtTime(t, startPos);
            particle.transform.position.setValueAtTime(t + dur * 0.4, midPos);
            particle.transform.position.setValueAtTime(t + dur, endPos);
            
            // Rotation (spinning)
            var rotSpeed = (Math.random() - 0.5) * 1080;
            particle.transform.rotation.setValueAtTime(t, 0);
            particle.transform.rotation.setValueAtTime(t + dur, rotSpeed);
            
            // Scale (pop in, shrink out)
            particle.transform.scale.setValueAtTime(t, [0, 0]);
            particle.transform.scale.setValueAtTime(t + 0.08, [130, 130]);
            particle.transform.scale.setValueAtTime(t + 0.15, [100, 100]);
            particle.transform.scale.setValueAtTime(t + dur * 0.8, [80, 80]);
            particle.transform.scale.setValueAtTime(t + dur, [40, 40]);
            
            // Opacity
            particle.transform.opacity.setValueAtTime(t, 0);
            particle.transform.opacity.setValueAtTime(t + 0.05, 100);
            particle.transform.opacity.setValueAtTime(t + dur * 0.7, 100);
            particle.transform.opacity.setValueAtTime(t + dur, 0);
            
            // Set layer timing
            particle.inPoint = t;
            particle.outPoint = t + dur + 0.1;
            
            // Apply easing
            applyEasing(particle.transform.position, "easeOutQuad");
        }
        
        confettiNull.inPoint = opts.triggerTime;
        confettiNull.outPoint = opts.triggerTime + opts.duration + 0.2;
        
        return confettiNull;
    }
    
    // ============================================
    // MILESTONE TEXT EFFECTS
    // ============================================
    
    function createMilestoneSlam(comp, options) {
        /*
         * options: {
         *   text: string,
         *   triggerTime: number,
         *   position: [x, y],
         *   fontSize: number,
         *   color: [r, g, b],
         *   duration: number,
         *   style: "slam" | "bounce" | "typewriter" | "scale"
         * }
         */
        
        var opts = {
            text: options.text || "100%",
            triggerTime: options.triggerTime || 0,
            position: options.position || [comp.width / 2, comp.height / 2],
            fontSize: options.fontSize || 160,
            color: options.color || CELEBRATION_CONFIG.colors.gold,
            duration: options.duration || CELEBRATION_CONFIG.durations.normal,
            style: options.style || "slam"
        };
        
        var textLayer = comp.layers.addText(opts.text);
        textLayer.name = "Milestone_" + opts.text.replace(/[^a-zA-Z0-9]/g, "");
        
        var textProp = textLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.font = "SF Pro Display Heavy";
        textDoc.fontSize = opts.fontSize;
        textDoc.fillColor = opts.color;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textDoc.tracking = 50;
        textProp.setValue(textDoc);
        
        textLayer.transform.position.setValue(opts.position);
        
        var t = opts.triggerTime;
        var dur = opts.duration;
        
        switch(opts.style) {
            case "slam":
                // Scale overshoot slam
                textLayer.transform.scale.setValueAtTime(t, [0, 0]);
                textLayer.transform.scale.setValueAtTime(t + 0.12, [140, 140]);
                textLayer.transform.scale.setValueAtTime(t + 0.25, [100, 100]);
                break;
                
            case "bounce":
                // Multiple bounces
                textLayer.transform.scale.setValueAtTime(t, [0, 0]);
                textLayer.transform.scale.setValueAtTime(t + 0.1, [120, 120]);
                textLayer.transform.scale.setValueAtTime(t + 0.2, [95, 95]);
                textLayer.transform.scale.setValueAtTime(t + 0.28, [105, 105]);
                textLayer.transform.scale.setValueAtTime(t + 0.35, [100, 100]);
                break;
                
            case "scale":
                // Simple scale up
                textLayer.transform.scale.setValueAtTime(t, [0, 0]);
                textLayer.transform.scale.setValueAtTime(t + 0.3, [100, 100]);
                break;
        }
        
        // Opacity fade
        textLayer.transform.opacity.setValueAtTime(t, 0);
        textLayer.transform.opacity.setValueAtTime(t + 0.08, 100);
        textLayer.transform.opacity.setValueAtTime(t + dur - 0.15, 100);
        textLayer.transform.opacity.setValueAtTime(t + dur, 0);
        
        textLayer.inPoint = t;
        textLayer.outPoint = t + dur;
        
        // Add glow effect
        var glow = textLayer.property("Effects").addProperty("ADBE Glow");
        glow.property("Glow Threshold").setValue(50);
        glow.property("Glow Radius").setValue(40);
        glow.property("Glow Intensity").setValue(1.5);
        
        // Animate glow
        glow.property("Glow Radius").setValueAtTime(t, 20);
        glow.property("Glow Radius").setValueAtTime(t + 0.2, 50);
        glow.property("Glow Radius").setValueAtTime(t + dur, 30);
        
        return textLayer;
    }
    
    // ============================================
    // EMOJI CELEBRATIONS
    // ============================================
    
    function createEmojiPop(comp, options) {
        /*
         * options: {
         *   emoji: string,
         *   triggerTime: number,
         *   position: [x, y],
         *   size: number,
         *   duration: number,
         *   style: "pop" | "spin" | "bounce"
         * }
         */
        
        var opts = {
            emoji: options.emoji || "🔥",
            triggerTime: options.triggerTime || 0,
            position: options.position || [comp.width / 2, comp.height / 2],
            size: options.size || 120,
            duration: options.duration || CELEBRATION_CONFIG.durations.normal,
            style: options.style || "pop"
        };
        
        var emojiLayer = comp.layers.addText(opts.emoji);
        emojiLayer.name = "Emoji_" + opts.triggerTime.toFixed(2);
        
        var textProp = emojiLayer.property("Source Text");
        var textDoc = textProp.value;
        textDoc.fontSize = opts.size;
        textDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
        textProp.setValue(textDoc);
        
        emojiLayer.transform.position.setValue(opts.position);
        
        var t = opts.triggerTime;
        var dur = opts.duration;
        
        switch(opts.style) {
            case "pop":
                emojiLayer.transform.scale.setValueAtTime(t, [0, 0]);
                emojiLayer.transform.scale.setValueAtTime(t + 0.15, [130, 130]);
                emojiLayer.transform.scale.setValueAtTime(t + 0.3, [100, 100]);
                break;
                
            case "spin":
                emojiLayer.transform.scale.setValueAtTime(t, [0, 0]);
                emojiLayer.transform.scale.setValueAtTime(t + 0.2, [100, 100]);
                emojiLayer.transform.rotation.setValueAtTime(t, -180);
                emojiLayer.transform.rotation.setValueAtTime(t + 0.3, 0);
                break;
                
            case "bounce":
                emojiLayer.transform.scale.setValueAtTime(t, [0, 0]);
                emojiLayer.transform.scale.setValueAtTime(t + 0.1, [140, 60]);
                emojiLayer.transform.scale.setValueAtTime(t + 0.2, [80, 120]);
                emojiLayer.transform.scale.setValueAtTime(t + 0.3, [105, 95]);
                emojiLayer.transform.scale.setValueAtTime(t + 0.4, [100, 100]);
                break;
        }
        
        // Opacity
        emojiLayer.transform.opacity.setValueAtTime(t, 0);
        emojiLayer.transform.opacity.setValueAtTime(t + 0.1, 100);
        emojiLayer.transform.opacity.setValueAtTime(t + dur - 0.2, 100);
        emojiLayer.transform.opacity.setValueAtTime(t + dur, 0);
        
        emojiLayer.inPoint = t;
        emojiLayer.outPoint = t + dur;
        
        return emojiLayer;
    }
    
    // ============================================
    // SCREEN EFFECTS
    // ============================================
    
    function createScreenShake(comp, options) {
        /*
         * Creates a null layer that can parent other layers
         * to apply screen shake effect
         * 
         * options: {
         *   triggerTime: number,
         *   intensity: "subtle" | "normal" | "heavy",
         *   duration: number
         * }
         */
        
        var opts = {
            triggerTime: options.triggerTime || 0,
            intensity: options.intensity || "normal",
            duration: options.duration || 0.4
        };
        
        var shakeNull = comp.layers.addNull();
        shakeNull.name = "ScreenShake_" + opts.triggerTime.toFixed(2);
        shakeNull.transform.position.setValue([comp.width / 2, comp.height / 2]);
        
        var amplitude;
        switch(opts.intensity) {
            case "subtle": amplitude = 5; break;
            case "heavy": amplitude = 20; break;
            default: amplitude = 12;
        }
        
        var freq = 20;
        var decay = 5;
        
        shakeNull.transform.position.expression = 
            "var t = time - " + opts.triggerTime + ";\n" +
            "var dur = " + opts.duration + ";\n" +
            "if (t >= 0 && t <= dur) {\n" +
            "  var amp = " + amplitude + ";\n" +
            "  var freq = " + freq + ";\n" +
            "  var decay = " + decay + ";\n" +
            "  var shake = Math.sin(t * freq * Math.PI) * amp * Math.exp(-decay * t);\n" +
            "  var shakeY = Math.cos(t * freq * Math.PI * 1.3) * amp * 0.7 * Math.exp(-decay * t);\n" +
            "  value + [shake, shakeY];\n" +
            "} else {\n" +
            "  value;\n" +
            "}";
        
        return shakeNull;
    }
    
    function createGlowPulse(comp, options) {
        /*
         * Creates pulsing glow effect
         * 
         * options: {
         *   triggerTime: number,
         *   position: [x, y],
         *   color: [r, g, b],
         *   size: number,
         *   duration: number
         * }
         */
        
        var opts = {
            triggerTime: options.triggerTime || 0,
            position: options.position || [comp.width / 2, comp.height / 2],
            color: options.color || CELEBRATION_CONFIG.colors.profit,
            size: options.size || 400,
            duration: options.duration || 0.6
        };
        
        var glowLayer = comp.layers.addShape();
        glowLayer.name = "GlowPulse_" + opts.triggerTime.toFixed(2);
        
        var contents = glowLayer.property("Contents");
        var ellipse = contents.addProperty("ADBE Vector Shape - Ellipse");
        ellipse.property("Size").setValue([opts.size, opts.size]);
        
        var fill = contents.addProperty("ADBE Vector Graphic - Fill");
        fill.property("Color").setValue(opts.color);
        fill.property("Opacity").setValue(60);
        
        glowLayer.transform.position.setValue(opts.position);
        
        var t = opts.triggerTime;
        var dur = opts.duration;
        
        // Expand and fade
        glowLayer.transform.scale.setValueAtTime(t, [30, 30]);
        glowLayer.transform.scale.setValueAtTime(t + dur, [150, 150]);
        
        glowLayer.transform.opacity.setValueAtTime(t, 80);
        glowLayer.transform.opacity.setValueAtTime(t + dur, 0);
        
        // Apply blur
        var blur = glowLayer.property("Effects").addProperty("ADBE Gaussian Blur 2");
        blur.property("Blurriness").setValue(60);
        
        glowLayer.inPoint = t;
        glowLayer.outPoint = t + dur + 0.1;
        
        return glowLayer;
    }
    
    // ============================================
    // UTILITY FUNCTIONS
    // ============================================
    
    function applyEasing(property, type) {
        var numKeys = property.numKeys;
        if (numKeys < 2) return;
        
        for (var i = 1; i <= numKeys; i++) {
            var easeIn, easeOut;
            
            switch(type) {
                case "easeOutExpo":
                    easeIn = new KeyframeEase(0.1, 100);
                    easeOut = new KeyframeEase(0.9, 20);
                    break;
                case "easeOutBack":
                    easeIn = new KeyframeEase(0.3, 100);
                    easeOut = new KeyframeEase(0.8, 50);
                    break;
                case "easeOutQuad":
                    easeIn = new KeyframeEase(0.2, 80);
                    easeOut = new KeyframeEase(0.8, 40);
                    break;
                default:
                    easeIn = new KeyframeEase(0.5, 50);
                    easeOut = new KeyframeEase(0.5, 50);
            }
            
            try {
                property.setTemporalEaseAtKey(i, [easeIn], [easeOut]);
            } catch(e) {
                // Some properties don't support easing
            }
        }
    }
    
    // ============================================
    // PRESETS - Common celebration combos
    // ============================================
    
    function create25PercentCelebration(comp, time) {
        // Matches Figma: +25% with ⭐ shooting star emoji
        var centerY = comp.height * 0.45;
        
        createMilestoneSlam(comp, {
            text: "+25%",
            triggerTime: time,
            position: [comp.width / 2, centerY + 40],
            fontSize: 140,
            color: CELEBRATION_CONFIG.colors.gold,
            style: "slam"
        });
        
        // Shooting star emoji (from Figma asset)
        createEmojiPop(comp, {
            emoji: "⭐",
            triggerTime: time + 0.05,
            position: [comp.width / 2, centerY - 30],
            size: 80,
            style: "pop"
        });
        
        createConfettiBurst(comp, {
            triggerTime: time,
            position: [comp.width / 2, centerY - 50],
            density: "normal"
        });
        
        createGlowPulse(comp, {
            triggerTime: time,
            position: [comp.width / 2, centerY],
            color: CELEBRATION_CONFIG.colors.gold,
            size: 300
        });
    }
    
    function create50PercentCelebration(comp, time) {
        // Matches Figma: +50% with 🔥 fire emoji
        var centerY = comp.height * 0.45;
        
        createMilestoneSlam(comp, {
            text: "+50%",
            triggerTime: time,
            position: [comp.width / 2, centerY + 40],
            fontSize: 140,
            color: CELEBRATION_CONFIG.colors.gold,
            style: "bounce"
        });
        
        // Fire emoji (from Figma asset)
        createEmojiPop(comp, {
            emoji: "🔥",
            triggerTime: time + 0.05,
            position: [comp.width / 2, centerY - 30],
            size: 100,
            style: "pop"
        });
        
        createConfettiBurst(comp, {
            triggerTime: time,
            position: [comp.width / 2, centerY - 50],
            density: "high"
        });
        
        createScreenShake(comp, {
            triggerTime: time,
            intensity: "subtle"
        });
    }
    
    function create2XCelebration(comp, time) {
        // Matches Figma: 2X! with 💰 money bag emoji
        var centerY = comp.height * 0.45;
        
        // Money bag emoji ABOVE the 2X text (from Figma layout)
        createEmojiPop(comp, {
            emoji: "💰",
            triggerTime: time + 0.05,
            position: [comp.width / 2, centerY - 50],
            size: 100,
            duration: 1.0,
            style: "bounce"
        });
        
        createMilestoneSlam(comp, {
            text: "2X!",
            triggerTime: time,
            position: [comp.width / 2, centerY + 40],
            fontSize: 180,
            color: CELEBRATION_CONFIG.colors.gold,
            duration: 1.2,
            style: "slam"
        });
        
        createConfettiBurst(comp, {
            triggerTime: time,
            position: [comp.width / 2, centerY - 100],
            density: "max"
        });
        
        createGlowPulse(comp, {
            triggerTime: time,
            position: [comp.width / 2, centerY],
            color: CELEBRATION_CONFIG.colors.gold,
            size: 500,
            duration: 0.8
        });
        
        createScreenShake(comp, {
            triggerTime: time,
            intensity: "normal",
            duration: 0.5
        });
    }
    
    // ============================================
    // EXPORT TO GLOBAL (for use by other scripts)
    // ============================================
    
    $.global.HitOneCelebrations = {
        config: CELEBRATION_CONFIG,
        createConfettiBurst: createConfettiBurst,
        createMilestoneSlam: createMilestoneSlam,
        createEmojiPop: createEmojiPop,
        createScreenShake: createScreenShake,
        createGlowPulse: createGlowPulse,
        presets: {
            celebrate25: create25PercentCelebration,
            celebrate50: create50PercentCelebration,
            celebrate2X: create2XCelebration
        }
    };
    
    // ============================================
    // DEMO / TEST (runs when executed directly)
    // ============================================
    
    function runDemo() {
        app.beginUndoGroup("Celebration Effects Demo");
        
        try {
            // Create test composition
            var comp = app.project.items.addComp(
                "Celebration_Effects_Demo",
                1920,
                1080,
                1,
                8,
                60
            );
            
            comp.bgColor = [0.05, 0.05, 0.08];
            
            // Demo each celebration type
            create25PercentCelebration(comp, 1.0);
            create50PercentCelebration(comp, 3.5);
            create2XCelebration(comp, 6.0);
            
            alert("Celebration Effects Demo created!\n\n" +
                  "Timeline:\n" +
                  "- 1.0s: 25% celebration\n" +
                  "- 3.5s: 50% celebration with 🔥\n" +
                  "- 6.0s: 2X! celebration with 💰\n\n" +
                  "Functions are also exported to:\n" +
                  "$.global.HitOneCelebrations");
            
        } catch(e) {
            alert("Error: " + e.toString());
        }
        
        app.endUndoGroup();
    }
    
    // Run demo when script is executed
    runDemo();
    
})();

