/*
 * HIT ONE HYPE VIDEO - SEQUENCED VERSION
 * =======================================
 * Properly timed trade progression
 */

(function() {
    
    var CONFIG = {
        comp: {
            name: "HIT_ONE_Hype_Video",
            width: 1920,
            height: 1080,
            fps: 60,
            duration: 15,
            bgColor: [0, 0, 0]
        },
        colors: {
            profit: [0.2, 0.9, 0.4],
            white: [1, 1, 1],
            milestone: [1.0, 0.85, 0.2],
            darkGreen: [0.08, 0.18, 0.12],
            cardBorder: [0.2, 0.5, 0.3]
        },
        // Trade progression beats
        beats: [
            { time: 0.5,  pnl: 0,      percent: 0 },
            { time: 2.0,  pnl: 0,      percent: 0 },
            { time: 3.5,  pnl: 31.87,  percent: 25 },
            { time: 5.5,  pnl: 63.75,  percent: 50 },
            { time: 8.0,  pnl: 95.63,  percent: 75 },
            { time: 11.0, pnl: 127.50, percent: 100 }
        ],
        celebrations: {
            c25: { time: 3.5, duration: 1.2, text: "+25%", emoji: "⭐" },
            c50: { time: 5.5, duration: 1.2, text: "+50%", emoji: "🔥" },
            c2x: { time: 11.0, duration: 2.0, text: "2X!", emoji: "💰" }
        }
    };
    
    function formatCurrency(val) {
        return (val >= 0 ? "+$" : "-$") + Math.abs(val).toFixed(2);
    }
    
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
            
            comp.bgColor = CONFIG.comp.bgColor;
            
            var centerX = CONFIG.comp.width / 2;
            var centerY = CONFIG.comp.height * 0.45;
            
            // ==========================================
            // BACKGROUND
            // ==========================================
            var bg = comp.layers.addSolid([0, 0, 0], "BG", CONFIG.comp.width, CONFIG.comp.height, 1);
            bg.moveToEnd();
            
            // ==========================================
            // TRADE CARD (visible throughout trade)
            // ==========================================
            var card = comp.layers.addShape();
            card.name = "Trade_Card";
            var cardContents = card.property("Contents");
            
            // Card background
            var cardRect = cardContents.addProperty("ADBE Vector Shape - Rect");
            cardRect.property("Size").setValue([900, 450]);
            cardRect.property("Roundness").setValue(40);
            
            var cardFill = cardContents.addProperty("ADBE Vector Graphic - Fill");
            cardFill.property("Color").setValue(CONFIG.colors.darkGreen);
            cardFill.property("Opacity").setValue(90);
            
            var cardStroke = cardContents.addProperty("ADBE Vector Graphic - Stroke");
            cardStroke.property("Color").setValue(CONFIG.colors.cardBorder);
            cardStroke.property("Stroke Width").setValue(2);
            cardStroke.property("Opacity").setValue(50);
            
            card.transform.position.setValue([centerX, centerY]);
            
            // Card fades in at start
            card.transform.opacity.setValueAtTime(0, 0);
            card.transform.opacity.setValueAtTime(0.5, 100);
            
            // ==========================================
            // WINNING STATUS (top left of card)
            // ==========================================
            var statusDot = comp.layers.addShape();
            statusDot.name = "Status_Dot";
            var dotContents = statusDot.property("Contents");
            var dot = dotContents.addProperty("ADBE Vector Shape - Ellipse");
            dot.property("Size").setValue([12, 12]);
            var dotFill = dotContents.addProperty("ADBE Vector Graphic - Fill");
            dotFill.property("Color").setValue(CONFIG.colors.profit);
            statusDot.transform.position.setValue([centerX - 380, centerY - 180]);
            statusDot.transform.opacity.setValueAtTime(0, 0);
            statusDot.transform.opacity.setValueAtTime(0.5, 100);
            
            var statusText = comp.layers.addText("WINNING");
            statusText.name = "Status_Text";
            var statusProp = statusText.property("Source Text");
            var statusDoc = statusProp.value;
            statusDoc.fontSize = 16;
            statusDoc.fillColor = CONFIG.colors.profit;
            statusProp.setValue(statusDoc);
            statusText.transform.position.setValue([centerX - 320, centerY - 175]);
            statusText.transform.opacity.setValueAtTime(0, 0);
            statusText.transform.opacity.setValueAtTime(0.5, 100);
            
            // ==========================================
            // P&L COUNTER (animates through beats)
            // ==========================================
            var pnlText = comp.layers.addText("+$0.00");
            pnlText.name = "PnL_Counter";
            var pnlProp = pnlText.property("Source Text");
            var pnlDoc = pnlProp.value;
            pnlDoc.fontSize = 120;
            pnlDoc.fillColor = CONFIG.colors.white;
            pnlDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
            pnlProp.setValue(pnlDoc);
            pnlText.transform.position.setValue([centerX, centerY - 20]);
            pnlText.transform.opacity.setValueAtTime(0, 0);
            pnlText.transform.opacity.setValueAtTime(0.5, 100);
            
            // Add slider control for P&L value animation
            var pnlSlider = pnlText.property("Effects").addProperty("ADBE Slider Control");
            pnlSlider.name = "PnL_Value";
            
            // Keyframe the P&L values
            for (var i = 0; i < CONFIG.beats.length; i++) {
                pnlSlider.property("Slider").setValueAtTime(CONFIG.beats[i].time, CONFIG.beats[i].pnl);
            }
            
            // Expression to format the P&L
            pnlProp.expression = 
                "var val = effect('PnL_Value')('Slider');\n" +
                "var prefix = val >= 0 ? '+$' : '-$';\n" +
                "prefix + Math.abs(val).toFixed(2);";
            
            // ==========================================
            // PERCENTAGE INDICATOR
            // ==========================================
            var percentText = comp.layers.addText("↑ 0%");
            percentText.name = "Percent_Indicator";
            var percentProp = percentText.property("Source Text");
            var percentDoc = percentProp.value;
            percentDoc.fontSize = 48;
            percentDoc.fillColor = CONFIG.colors.profit;
            percentDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
            percentProp.setValue(percentDoc);
            percentText.transform.position.setValue([centerX, centerY + 60]);
            
            // Add slider for percentage
            var pctSlider = percentText.property("Effects").addProperty("ADBE Slider Control");
            pctSlider.name = "Percent_Value";
            
            for (var j = 0; j < CONFIG.beats.length; j++) {
                pctSlider.property("Slider").setValueAtTime(CONFIG.beats[j].time, CONFIG.beats[j].percent);
            }
            
            percentProp.expression = 
                "var val = Math.round(effect('Percent_Value')('Slider'));\n" +
                "val > 0 ? '↑ ' + val + '%' : '';";
            
            percentText.transform.opacity.setValueAtTime(0, 0);
            percentText.transform.opacity.setValueAtTime(2.0, 0);
            percentText.transform.opacity.setValueAtTime(2.5, 100);
            
            // ==========================================
            // CHART LINE (rises with gains)
            // ==========================================
            var chartLine = comp.layers.addShape();
            chartLine.name = "Chart_Line";
            var chartContents = chartLine.property("Contents");
            
            var pathGroup = chartContents.addProperty("ADBE Vector Group");
            var pathShape = pathGroup.property("Contents").addProperty("ADBE Vector Shape - Group");
            var pathStroke = pathGroup.property("Contents").addProperty("ADBE Vector Graphic - Stroke");
            pathStroke.property("Color").setValue(CONFIG.colors.profit);
            pathStroke.property("Stroke Width").setValue(4);
            
            chartLine.transform.position.setValue([centerX, centerY + 130]);
            chartLine.transform.opacity.setValueAtTime(0, 0);
            chartLine.transform.opacity.setValueAtTime(0.5, 100);
            
            // Animate chart path based on P&L
            pathShape.property("Path").expression = 
                "var pnlLayer = thisComp.layer('PnL_Counter');\n" +
                "var pnl = pnlLayer.effect('PnL_Value')('Slider');\n" +
                "var maxPnl = 127.5;\n" +
                "var rise = (pnl / maxPnl) * 80;\n" +
                "createPath([[-350, 40], [0, 40 - rise*0.5], [350, 40 - rise]], [], [], false);";
            
            // ==========================================
            // ENTRY DOT
            // ==========================================
            var entryDot = comp.layers.addShape();
            entryDot.name = "Entry_Dot";
            var entryContents = entryDot.property("Contents");
            var entryCircle = entryContents.addProperty("ADBE Vector Shape - Ellipse");
            entryCircle.property("Size").setValue([20, 20]);
            var entryFill = entryContents.addProperty("ADBE Vector Graphic - Fill");
            entryFill.property("Color").setValue(CONFIG.colors.profit);
            entryDot.transform.position.setValue([centerX - 350, centerY + 170]);
            entryDot.transform.opacity.setValueAtTime(0, 0);
            entryDot.transform.opacity.setValueAtTime(0.5, 100);
            
            // ==========================================
            // ENDPOINT DOT (moves up with gains)
            // ==========================================
            var endDot = comp.layers.addShape();
            endDot.name = "End_Dot";
            var endContents = endDot.property("Contents");
            
            // Glow
            var endGlow = endContents.addProperty("ADBE Vector Shape - Ellipse");
            endGlow.property("Size").setValue([40, 40]);
            var glowFill = endContents.addProperty("ADBE Vector Graphic - Fill");
            glowFill.property("Color").setValue(CONFIG.colors.profit);
            glowFill.property("Opacity").setValue(40);
            
            // Core
            var endCore = endContents.addProperty("ADBE Vector Shape - Ellipse");
            endCore.property("Size").setValue([20, 20]);
            var coreFill = endContents.addProperty("ADBE Vector Graphic - Fill");
            coreFill.property("Color").setValue(CONFIG.colors.white);
            
            endDot.transform.opacity.setValueAtTime(0, 0);
            endDot.transform.opacity.setValueAtTime(0.5, 100);
            
            // Position follows chart
            endDot.transform.position.expression = 
                "var pnlLayer = thisComp.layer('PnL_Counter');\n" +
                "var pnl = pnlLayer.effect('PnL_Value')('Slider');\n" +
                "var maxPnl = 127.5;\n" +
                "var rise = (pnl / maxPnl) * 80;\n" +
                "var baseX = " + centerX + " + 350;\n" +
                "var baseY = " + (centerY + 170) + ";\n" +
                "[baseX, baseY - rise];";
            
            // ==========================================
            // 25% CELEBRATION
            // ==========================================
            var c25 = CONFIG.celebrations.c25;
            
            var emoji25 = comp.layers.addText(c25.emoji);
            emoji25.name = "Emoji_25";
            var e25Prop = emoji25.property("Source Text");
            var e25Doc = e25Prop.value;
            e25Doc.fontSize = 80;
            e25Prop.setValue(e25Doc);
            emoji25.transform.position.setValue([centerX, centerY - 60]);
            emoji25.inPoint = c25.time;
            emoji25.outPoint = c25.time + c25.duration;
            emoji25.transform.scale.setValueAtTime(c25.time, [0, 0]);
            emoji25.transform.scale.setValueAtTime(c25.time + 0.15, [120, 120]);
            emoji25.transform.scale.setValueAtTime(c25.time + 0.3, [100, 100]);
            
            var text25 = comp.layers.addText(c25.text);
            text25.name = "Milestone_25";
            var t25Prop = text25.property("Source Text");
            var t25Doc = t25Prop.value;
            t25Doc.fontSize = 140;
            t25Doc.fillColor = CONFIG.colors.milestone;
            t25Doc.justification = ParagraphJustification.CENTER_JUSTIFY;
            t25Prop.setValue(t25Doc);
            text25.transform.position.setValue([centerX, centerY + 50]);
            text25.inPoint = c25.time;
            text25.outPoint = c25.time + c25.duration;
            text25.transform.scale.setValueAtTime(c25.time, [0, 0]);
            text25.transform.scale.setValueAtTime(c25.time + 0.12, [130, 130]);
            text25.transform.scale.setValueAtTime(c25.time + 0.25, [100, 100]);
            
            // ==========================================
            // 50% CELEBRATION
            // ==========================================
            var c50 = CONFIG.celebrations.c50;
            
            var emoji50 = comp.layers.addText(c50.emoji);
            emoji50.name = "Emoji_50";
            var e50Prop = emoji50.property("Source Text");
            var e50Doc = e50Prop.value;
            e50Doc.fontSize = 100;
            e50Prop.setValue(e50Doc);
            emoji50.transform.position.setValue([centerX, centerY - 60]);
            emoji50.inPoint = c50.time;
            emoji50.outPoint = c50.time + c50.duration;
            emoji50.transform.scale.setValueAtTime(c50.time, [0, 0]);
            emoji50.transform.scale.setValueAtTime(c50.time + 0.15, [120, 120]);
            emoji50.transform.scale.setValueAtTime(c50.time + 0.3, [100, 100]);
            
            var text50 = comp.layers.addText(c50.text);
            text50.name = "Milestone_50";
            var t50Prop = text50.property("Source Text");
            var t50Doc = t50Prop.value;
            t50Doc.fontSize = 140;
            t50Doc.fillColor = CONFIG.colors.milestone;
            t50Doc.justification = ParagraphJustification.CENTER_JUSTIFY;
            t50Prop.setValue(t50Doc);
            text50.transform.position.setValue([centerX, centerY + 50]);
            text50.inPoint = c50.time;
            text50.outPoint = c50.time + c50.duration;
            text50.transform.scale.setValueAtTime(c50.time, [0, 0]);
            text50.transform.scale.setValueAtTime(c50.time + 0.12, [130, 130]);
            text50.transform.scale.setValueAtTime(c50.time + 0.25, [100, 100]);
            
            // ==========================================
            // 2X CELEBRATION (FINALE)
            // ==========================================
            var c2x = CONFIG.celebrations.c2x;
            
            var emoji2x = comp.layers.addText(c2x.emoji);
            emoji2x.name = "Emoji_2X";
            var e2xProp = emoji2x.property("Source Text");
            var e2xDoc = e2xProp.value;
            e2xDoc.fontSize = 120;
            e2xProp.setValue(e2xDoc);
            emoji2x.transform.position.setValue([centerX, centerY - 80]);
            emoji2x.inPoint = c2x.time;
            emoji2x.outPoint = c2x.time + c2x.duration;
            emoji2x.transform.scale.setValueAtTime(c2x.time, [0, 0]);
            emoji2x.transform.scale.setValueAtTime(c2x.time + 0.2, [140, 140]);
            emoji2x.transform.scale.setValueAtTime(c2x.time + 0.4, [100, 100]);
            
            var text2x = comp.layers.addText(c2x.text);
            text2x.name = "Milestone_2X";
            var t2xProp = text2x.property("Source Text");
            var t2xDoc = t2xProp.value;
            t2xDoc.fontSize = 200;
            t2xDoc.fillColor = CONFIG.colors.milestone;
            t2xDoc.justification = ParagraphJustification.CENTER_JUSTIFY;
            t2xProp.setValue(t2xDoc);
            text2x.transform.position.setValue([centerX, centerY + 60]);
            text2x.inPoint = c2x.time;
            text2x.outPoint = c2x.time + c2x.duration;
            text2x.transform.scale.setValueAtTime(c2x.time + 0.1, [0, 0]);
            text2x.transform.scale.setValueAtTime(c2x.time + 0.25, [150, 150]);
            text2x.transform.scale.setValueAtTime(c2x.time + 0.45, [100, 100]);
            
            // ==========================================
            // ADD MARKERS FOR AUDIO SYNC
            // ==========================================
            comp.markerProperty.setValueAtTime(0.5, new MarkerValue("TRADE_START"));
            comp.markerProperty.setValueAtTime(c25.time, new MarkerValue("25%"));
            comp.markerProperty.setValueAtTime(c50.time, new MarkerValue("50%"));
            comp.markerProperty.setValueAtTime(c2x.time, new MarkerValue("2X"));
            
            alert("HIT ONE Hype Video created!\n\n" +
                  "Timeline:\n" +
                  "0.5s - Trade starts\n" +
                  "3.5s - 25% celebration ⭐\n" +
                  "5.5s - 50% celebration 🔥\n" +
                  "11.0s - 2X celebration 💰\n\n" +
                  "The P&L counter animates:\n" +
                  "$0 → $31.87 → $63.75 → $95.63 → $127.50\n\n" +
                  "Markers added for audio sync!");
            
        } catch(e) {
            alert("Error: " + e.toString() + "\n\nLine: " + e.line);
        }
        
        app.endUndoGroup();
    }
    
    buildHypeVideo();
    
})();
