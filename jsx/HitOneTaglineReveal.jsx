/*
 * HIT ONE - FAST & BOLD
 * ======================
 * Text 1 → Text 2 → Logo (centered)
 * 5 seconds total
 */

(function() {
    
    var CONFIG = {
        comp: { width: 1920, height: 1080, fps: 60, duration: 5 },
        timing: {
            text1_in: 0.2, text1_out: 1.6,
            text2_in: 2.0, text2_out: 3.0,
            logo_in: 3.4
        },
        logo: { scale: 12, names: ["Vector-16.png", "Vector-16", "Logo", "HitOne"] }
    };
    
    // ============================================
    // HELPERS
    // ============================================
    function setSnap(p, i) { 
        try { p.setTemporalEaseAtKey(i, [new KeyframeEase(0, 0)], [new KeyframeEase(75, 75)]); } catch(err) {} 
    }
    
    function setSmooth(p, i) { 
        try { var ease = new KeyframeEase(33, 100); p.setTemporalEaseAtKey(i, [ease], [ease]); } catch(err) {} 
    }
    
    function setBounce(p, i) {
        try { p.setTemporalEaseAtKey(i, [new KeyframeEase(70, 80)], [new KeyframeEase(30, 80)]); } catch(err) {}
    }
    
    function addBlur(layer, value, animated) {
        try {
            var blur = layer.property("Effects").addProperty("ADBE Gaussian Blur 2");
            if (animated) {
                blur.property("Blurriness").setValueAtTime(animated.t, animated.from);
                blur.property("Blurriness").setValueAtTime(animated.t + animated.dur, animated.to);
            } else {
                blur.property("Blurriness").setValue(value);
            }
        } catch(err) {}
    }
    
    function addShadow(layer, opacity, distance, softness) {
        try {
            var shadow = layer.property("Effects").addProperty("ADBE Drop Shadow");
            shadow.property("Opacity").setValue(opacity);
            shadow.property("Distance").setValue(distance);
            shadow.property("Softness").setValue(softness);
        } catch(err) {}
    }
    
    function createGlow(layer, name, blurAmt, opacityMult, inPt, outPt) {
        var glow = layer.duplicate();
        glow.name = name;
        glow.moveAfter(layer);
        addBlur(glow, blurAmt);
        glow.transform.opacity.expression = "thisComp.layer('" + layer.name + "').transform.opacity * " + opacityMult;
        if (inPt !== undefined) glow.inPoint = inPt;
        glow.outPoint = outPt;
        return glow;
    }
    
    function findLogo(comp) {
        for (var i = 1; i <= comp.numLayers; i++) {
            for (var j = 0; j < CONFIG.logo.names.length; j++) {
                if (comp.layer(i).name.indexOf(CONFIG.logo.names[j]) !== -1) return comp.layer(i);
            }
        }
        return null;
    }
    
    function getCenter(comp) { return [comp.width / 2, comp.height / 2]; }
    
    // ============================================
    // TEXT 1 - BIG BOLD FAST
    // ============================================
    function createText1(comp) {
        var t = CONFIG.timing.text1_in;
        var outT = CONFIG.timing.text1_out;
        var center = getCenter(comp);
        
        var layer = comp.layers.addText("Hit goes 0 to 1000 in less than one");
        layer.name = "Text1";
        
        var doc = layer.property("Source Text").value;
        doc.resetCharStyle();
        doc.fontSize = 95;
        doc.fillColor = [1, 1, 1];
        doc.justification = ParagraphJustification.CENTER_JUSTIFY;
        doc.tracking = -15;
        layer.property("Source Text").setValue(doc);
        
        layer.transform.position.setValue(center);
        layer.motionBlur = true;
        
        // IN: Scale from big + blur clear
        layer.transform.scale.setValueAtTime(t, [115, 115]);
        layer.transform.scale.setValueAtTime(t + 0.2, [100, 100]);
        setSnap(layer.transform.scale, 1);
        setBounce(layer.transform.scale, 2);
        
        layer.transform.opacity.setValueAtTime(t, 0);
        layer.transform.opacity.setValueAtTime(t + 0.12, 100);
        
        addBlur(layer, 0, {t: t, from: 25, to: 0, dur: 0.15});
        addShadow(layer, 50, 8, 20);
        
        // OUT
        layer.transform.opacity.setValueAtTime(outT, 100);
        layer.transform.opacity.setValueAtTime(outT + 0.2, 0);
        layer.transform.scale.setValueAtTime(outT, [100, 100]);
        layer.transform.scale.setValueAtTime(outT + 0.2, [98, 98]);
        layer.outPoint = outT + 0.25;
        
        createGlow(layer, "Text1_Glow", 30, 0.4, undefined, outT + 0.25);
        return layer;
    }
    
    // ============================================
    // TEXT 2 - TAGLINE
    // ============================================
    function createText2(comp) {
        var t = CONFIG.timing.text2_in;
        var outT = CONFIG.timing.text2_out;
        var center = getCenter(comp);
        
        var layer = comp.layers.addText("The fastest way to feel something");
        layer.name = "Text2";
        
        var doc = layer.property("Source Text").value;
        doc.resetCharStyle();
        doc.fontSize = 65;
        doc.fillColor = [0.9, 0.9, 0.92];
        doc.justification = ParagraphJustification.CENTER_JUSTIFY;
        doc.tracking = 30;
        layer.property("Source Text").setValue(doc);
        
        layer.inPoint = t;
        
        // Smooth fade + rise
        layer.transform.opacity.setValueAtTime(t, 0);
        layer.transform.opacity.setValueAtTime(t + 0.3, 100);
        setSmooth(layer.transform.opacity, 1);
        setSmooth(layer.transform.opacity, 2);
        
        layer.transform.position.setValueAtTime(t, [center[0], center[1] + 25]);
        layer.transform.position.setValueAtTime(t + 0.4, center);
        setSmooth(layer.transform.position, 1);
        setSmooth(layer.transform.position, 2);
        
        addBlur(layer, 0, {t: t, from: 15, to: 0, dur: 0.35});
        addShadow(layer, 40, 6, 18);
        
        // OUT
        layer.transform.opacity.setValueAtTime(outT, 100);
        layer.transform.opacity.setValueAtTime(outT + 0.25, 0);
        layer.outPoint = outT + 0.3;
        
        createGlow(layer, "Text2_Glow", 25, 0.35, t, outT + 0.3);
        return layer;
    }
    
    // ============================================
    // LOGO - CENTERED
    // ============================================
    function animateLogo(logo, comp) {
        var t = CONFIG.timing.logo_in;
        var scale = CONFIG.logo.scale;
        
        logo.transform.position.setValue(getCenter(comp));
        logo.inPoint = t;
        logo.motionBlur = true;
        
        // Pop in with bounce
        logo.transform.scale.setValueAtTime(t, [0, 0]);
        logo.transform.scale.setValueAtTime(t + 0.18, [scale * 1.12, scale * 1.12]);
        logo.transform.scale.setValueAtTime(t + 0.3, [scale * 0.97, scale * 0.97]);
        logo.transform.scale.setValueAtTime(t + 0.42, [scale, scale]);
        setSnap(logo.transform.scale, 1);
        setSnap(logo.transform.scale, 2);
        setBounce(logo.transform.scale, 3);
        setBounce(logo.transform.scale, 4);
        
        logo.transform.opacity.setValueAtTime(t, 0);
        logo.transform.opacity.setValueAtTime(t + 0.1, 100);
        
        addShadow(logo, 50, 10, 30);
        return logo;
    }
    
    // ============================================
    // FLASH & SWEEP
    // ============================================
    function createFlash(comp, time) {
        var f = comp.layers.addSolid([1, 1, 1], "Flash", comp.width, comp.height, 1);
        f.transform.opacity.setValueAtTime(time, 0);
        f.transform.opacity.setValueAtTime(time + 0.02, 20);
        f.transform.opacity.setValueAtTime(time + 0.1, 0);
        f.blendingMode = BlendingMode.ADD;
        f.inPoint = time;
        f.outPoint = time + 0.12;
        return f;
    }
    
    function createSweep(comp, time) {
        var s = comp.layers.addShape();
        s.name = "Sweep";
        
        var c = s.property("Contents");
        var r = c.addProperty("ADBE Vector Shape - Rect");
        r.property("Size").setValue([120, comp.height * 1.4]);
        r.property("Roundness").setValue(60);
        
        var f = c.addProperty("ADBE Vector Graphic - Fill");
        f.property("Color").setValue([1, 1, 1]);
        f.property("Opacity").setValue(12);
        
        s.transform.position.setValueAtTime(time, [-100, comp.height / 2]);
        s.transform.position.setValueAtTime(time + 0.25, [comp.width + 100, comp.height / 2]);
        setSnap(s.transform.position, 1);
        
        s.transform.rotation.setValue(10);
        s.motionBlur = true;
        addBlur(s, 35);
        
        s.inPoint = time;
        s.outPoint = time + 0.3;
        return s;
    }
    
    // ============================================
    // BUILD
    // ============================================
    function build() {
        app.beginUndoGroup("HIT ONE Fast");
        
        try {
            var comp = app.project.activeItem;
            
            if (!comp || !(comp instanceof CompItem)) {
                comp = app.project.items.addComp("HIT_ONE_5sec", 
                    CONFIG.comp.width, CONFIG.comp.height, 1, 
                    CONFIG.comp.duration, CONFIG.comp.fps);
                comp.bgColor = [0.02, 0.02, 0.03];
                var bg = comp.layers.addSolid([0.02, 0.02, 0.03], "BG", comp.width, comp.height, 1);
                bg.moveToEnd();
            }
            
            comp.motionBlur = true;
            
            // Text 1
            createText1(comp);
            createFlash(comp, CONFIG.timing.text1_in);
            createSweep(comp, CONFIG.timing.text1_in);
            
            // Text 2
            createText2(comp);
            
            // Logo
            var logo = findLogo(comp);
            if (logo) {
                animateLogo(logo, comp);
                createSweep(comp, CONFIG.timing.logo_in);
            }
            
            // Markers
            comp.markerProperty.setValueAtTime(CONFIG.timing.text1_in, new MarkerValue("TEXT 1"));
            comp.markerProperty.setValueAtTime(CONFIG.timing.text2_in, new MarkerValue("TEXT 2"));
            comp.markerProperty.setValueAtTime(CONFIG.timing.logo_in, new MarkerValue("LOGO"));
            
            alert("✨ HIT ONE - 5 SECONDS ✨\n\n" +
                  "Timeline:\n" +
                  "0.2s - Text 1 (95px)\n" +
                  "2.0s - Text 2 (65px)\n" +
                  "3.4s - Logo (centered)\n\n" +
                  "Duration: 5s");
            
        } catch(e) {
            alert("Error: " + e.toString() + "\nLine: " + e.line);
        }
        
        app.endUndoGroup();
    }
    
    build();
    
})();
