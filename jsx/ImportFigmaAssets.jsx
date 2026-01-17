/*
 * FIGMA ASSET IMPORTER - After Effects JSX Script
 * ================================================
 * Imports and organizes Figma-exported PNGs for HIT ONE hype video
 * 
 * Expected file naming convention:
 * - iPhone 16 Pro -.png      (01 - Trade Start)
 * - iPhone 16 Pro --1.png    (02 - Initial Movement)
 * - iPhone 16 Pro --2.png    (03 - First Gain +25%)
 * - etc.
 */

(function() {
    
    // ============================================
    // CONFIGURATION
    // ============================================
    
    var CONFIG = {
        // Expected files in order
        mainScreens: [
            { file: "iPhone 16 Pro -.png",    name: "01_Trade_Start",    time: 0.5 },
            { file: "iPhone 16 Pro --1.png",  name: "02_Initial_Move",   time: 2.0 },
            { file: "iPhone 16 Pro --2.png",  name: "03_Gain_25",        time: 3.5 },
            { file: "iPhone 16 Pro --3.png",  name: "04_Celebrate_25",   time: 5.0 },
            { file: "iPhone 16 Pro --4.png",  name: "05_Gain_50",        time: 6.5 },
            { file: "iPhone 16 Pro --5.png",  name: "06_Celebrate_50",   time: 8.0 },
            { file: "iPhone 16 Pro --6.png",  name: "07_Gain_75",        time: 9.5 },
            { file: "iPhone 16 Pro --7.png",  name: "08_Buying",         time: 10.5 },
            { file: "iPhone 16 Pro --8.png",  name: "09_Gain_100",       time: 12.0 },
            { file: "iPhone 16 Pro --9.png",  name: "10_Celebrate_2X",   time: 13.5 },
            { file: "iPhone 16 Pro --0.png",  name: "11_Reset",          time: 14.5 }
        ],
        
        uiComponents: [
            { file: "Container.png",    name: "UI_Close_Idle" },
            { file: "Container-1.png",  name: "UI_Close_Confirm" },
            { file: "Container-2.png",  name: "UI_Closing_Spinner" },
            { file: "Slider Low.png",   name: "UI_Slider_Low" },
            { file: "Slider High.png",  name: "UI_Slider_High" },
            { file: "HitButton.png",    name: "UI_Add_Position" },
            { file: "HitButton-1.png",  name: "UI_Reduce_Position" }
        ],
        
        slotMachine: [
            { file: "1.1_ SLOT MACHINE - IDLE STATE.png",                      name: "SM_01_Idle",           time: 0 },
            { file: "1.2_ SLOT MACHINE- SPINNING STATE (with shimmer).png",    name: "SM_02_Spinning",       time: 0.5 },
            { file: "1.3_ SLOT MACHINE- ASSET LOCKED (First Reveal).png",      name: "SM_03_Asset_Locked",   time: 1.5 },
            { file: "1.4_ SLOT MACHINE - LEVERAGE LOCKED (Second Reveal).png", name: "SM_04_Leverage_Locked", time: 1.9 },
            { file: "1.5_ SLOT MACHINE - FULLY REVEALED (All Locked).png",     name: "SM_05_Fully_Revealed", time: 2.3 }
        ],
        
        comp: {
            width: 1920,
            height: 1080,
            fps: 60,
            duration: 16
        }
    };
    
    // ============================================
    // UTILITY FUNCTIONS
    // ============================================
    
    function selectFolder() {
        var folder = Folder.selectDialog("Select folder containing Figma exports");
        return folder;
    }
    
    function fileExists(folder, filename) {
        var file = new File(folder.fsName + "/" + filename);
        return file.exists;
    }
    
    function importFile(folder, filename) {
        var file = new File(folder.fsName + "/" + filename);
        if (!file.exists) {
            return null;
        }
        
        var importOptions = new ImportOptions(file);
        importOptions.importAs = ImportAsType.FOOTAGE;
        
        return app.project.importFile(importOptions);
    }
    
    function createFolder(name) {
        // Create folder in project panel
        for (var i = 1; i <= app.project.numItems; i++) {
            if (app.project.item(i) instanceof FolderItem && 
                app.project.item(i).name === name) {
                return app.project.item(i);
            }
        }
        return app.project.items.addFolder(name);
    }
    
    // ============================================
    // IMPORT FUNCTIONS
    // ============================================
    
    function importAllAssets(sourceFolder) {
        var results = {
            imported: [],
            missing: [],
            folders: {}
        };
        
        // Create organization folders
        results.folders.root = createFolder("HIT_ONE_Assets");
        results.folders.screens = createFolder("Main_Screens");
        results.folders.screens.parentFolder = results.folders.root;
        results.folders.ui = createFolder("UI_Components");
        results.folders.ui.parentFolder = results.folders.root;
        results.folders.slotMachine = createFolder("Slot_Machine");
        results.folders.slotMachine.parentFolder = results.folders.root;
        
        // Import main screens
        for (var i = 0; i < CONFIG.mainScreens.length; i++) {
            var screen = CONFIG.mainScreens[i];
            var footage = importFile(sourceFolder, screen.file);
            
            if (footage) {
                footage.name = screen.name;
                footage.parentFolder = results.folders.screens;
                results.imported.push({
                    item: footage,
                    config: screen,
                    type: "screen"
                });
            } else {
                results.missing.push(screen.file);
            }
        }
        
        // Import UI components
        for (var j = 0; j < CONFIG.uiComponents.length; j++) {
            var component = CONFIG.uiComponents[j];
            var footage = importFile(sourceFolder, component.file);
            
            if (footage) {
                footage.name = component.name;
                footage.parentFolder = results.folders.ui;
                results.imported.push({
                    item: footage,
                    config: component,
                    type: "ui"
                });
            } else {
                results.missing.push(component.file);
            }
        }
        
        // Import Slot Machine states
        for (var k = 0; k < CONFIG.slotMachine.length; k++) {
            var slotState = CONFIG.slotMachine[k];
            var footage = importFile(sourceFolder, slotState.file);
            
            if (footage) {
                footage.name = slotState.name;
                footage.parentFolder = results.folders.slotMachine;
                results.imported.push({
                    item: footage,
                    config: slotState,
                    type: "slotMachine"
                });
            } else {
                results.missing.push(slotState.file);
            }
        }
        
        return results;
    }
    
    function createSequenceComp(importResults) {
        // Create composition with imported screens as sequence
        var comp = app.project.items.addComp(
            "HIT_ONE_Screen_Sequence",
            CONFIG.comp.width,
            CONFIG.comp.height,
            1,
            CONFIG.comp.duration,
            CONFIG.comp.fps
        );
        
        comp.bgColor = [0.05, 0.05, 0.08];
        
        // Add each screen at its designated time
        var screens = importResults.imported.filter(function(item) {
            return item.type === "screen";
        });
        
        for (var i = 0; i < screens.length; i++) {
            var screenData = screens[i];
            var layer = comp.layers.add(screenData.item);
            
            layer.name = screenData.config.name;
            layer.startTime = screenData.config.time;
            
            // Calculate duration based on next screen or end
            var nextTime = (i < screens.length - 1) 
                ? screens[i + 1].config.time 
                : CONFIG.comp.duration;
            
            layer.outPoint = nextTime;
            
            // Center and scale to fit
            layer.transform.anchorPoint.setValue([
                screenData.item.width / 2,
                screenData.item.height / 2
            ]);
            layer.transform.position.setValue([
                CONFIG.comp.width / 2,
                CONFIG.comp.height / 2
            ]);
            
            // Scale to fit composition
            var scaleX = CONFIG.comp.width / screenData.item.width * 100;
            var scaleY = CONFIG.comp.height / screenData.item.height * 100;
            var scale = Math.max(scaleX, scaleY);
            layer.transform.scale.setValue([scale, scale]);
            
            // Add fade transitions
            var fadeTime = 0.2;
            layer.transform.opacity.setValueAtTime(layer.startTime, 0);
            layer.transform.opacity.setValueAtTime(layer.startTime + fadeTime, 100);
            layer.transform.opacity.setValueAtTime(layer.outPoint - fadeTime, 100);
            layer.transform.opacity.setValueAtTime(layer.outPoint, 0);
        }
        
        return comp;
    }
    
    function createSlotMachineComp(importResults) {
        // Create composition with slot machine states as crossfade sequence
        var comp = app.project.items.addComp(
            "PRE_SlotMachine_FromAssets",
            CONFIG.comp.width,
            400, // Shorter height for slot area
            1,
            4, // 4 second duration
            CONFIG.comp.fps
        );
        
        comp.bgColor = [0.04, 0.06, 0.12];
        
        var slotItems = importResults.imported.filter(function(item) {
            return item.type === "slotMachine";
        });
        
        // Sort by time
        slotItems.sort(function(a, b) {
            return a.config.time - b.config.time;
        });
        
        for (var i = 0; i < slotItems.length; i++) {
            var slotData = slotItems[i];
            var layer = comp.layers.add(slotData.item);
            
            layer.name = slotData.config.name;
            layer.startTime = slotData.config.time;
            
            // Calculate duration
            var nextTime = (i < slotItems.length - 1) 
                ? slotItems[i + 1].config.time 
                : 3.5;
            
            layer.outPoint = nextTime + 0.3; // Slight overlap for crossfade
            
            // Center and scale
            layer.transform.anchorPoint.setValue([
                slotData.item.width / 2,
                slotData.item.height / 2
            ]);
            layer.transform.position.setValue([
                CONFIG.comp.width / 2,
                200
            ]);
            
            // Scale to fit
            var scaleX = CONFIG.comp.width / slotData.item.width * 100 * 0.9;
            layer.transform.scale.setValue([scaleX, scaleX]);
            
            // Crossfade transitions
            var fadeTime = 0.15;
            layer.transform.opacity.setValueAtTime(layer.startTime, 0);
            layer.transform.opacity.setValueAtTime(layer.startTime + fadeTime, 100);
            
            if (i < slotItems.length - 1) {
                layer.transform.opacity.setValueAtTime(nextTime - fadeTime, 100);
                layer.transform.opacity.setValueAtTime(nextTime + fadeTime, 0);
            }
            
            // Add scale pop on reveal states (index 2, 3, 4)
            if (i >= 2) {
                var popTime = slotData.config.time;
                layer.transform.scale.setValueAtTime(popTime, [scaleX * 0.95, scaleX * 0.95]);
                layer.transform.scale.setValueAtTime(popTime + 0.08, [scaleX * 1.03, scaleX * 1.03]);
                layer.transform.scale.setValueAtTime(popTime + 0.2, [scaleX, scaleX]);
            }
        }
        
        // Add markers
        comp.markerProperty.setValueAtTime(0.5, new MarkerValue("SPIN_START"));
        comp.markerProperty.setValueAtTime(1.5, new MarkerValue("LOCK_ASSET"));
        comp.markerProperty.setValueAtTime(1.9, new MarkerValue("LOCK_LEVERAGE"));
        comp.markerProperty.setValueAtTime(2.3, new MarkerValue("LOCK_SIDE"));
        
        return comp;
    }
    
    function createUIComponentsComp(importResults) {
        // Create composition showcasing UI components
        var comp = app.project.items.addComp(
            "HIT_ONE_UI_Components",
            CONFIG.comp.width,
            CONFIG.comp.height,
            1,
            8, // 8 second showcase
            CONFIG.comp.fps
        );
        
        comp.bgColor = [0.08, 0.08, 0.1];
        
        var uiItems = importResults.imported.filter(function(item) {
            return item.type === "ui";
        });
        
        var timeOffset = 0;
        var componentDuration = 1.5;
        
        for (var i = 0; i < uiItems.length; i++) {
            var uiData = uiItems[i];
            var layer = comp.layers.add(uiData.item);
            
            layer.name = uiData.config.name;
            layer.startTime = timeOffset;
            layer.outPoint = timeOffset + componentDuration;
            
            // Center component
            layer.transform.anchorPoint.setValue([
                uiData.item.width / 2,
                uiData.item.height / 2
            ]);
            layer.transform.position.setValue([
                CONFIG.comp.width / 2,
                CONFIG.comp.height / 2
            ]);
            
            // Pop-in animation
            layer.transform.scale.setValueAtTime(timeOffset, [0, 0]);
            layer.transform.scale.setValueAtTime(timeOffset + 0.2, [110, 110]);
            layer.transform.scale.setValueAtTime(timeOffset + 0.35, [100, 100]);
            
            layer.transform.opacity.setValueAtTime(timeOffset, 0);
            layer.transform.opacity.setValueAtTime(timeOffset + 0.1, 100);
            layer.transform.opacity.setValueAtTime(timeOffset + componentDuration - 0.2, 100);
            layer.transform.opacity.setValueAtTime(timeOffset + componentDuration, 0);
            
            timeOffset += componentDuration;
        }
        
        return comp;
    }
    
    // ============================================
    // MAIN FUNCTION
    // ============================================
    
    function main() {
        app.beginUndoGroup("Import Figma Assets");
        
        try {
            // Select source folder
            var sourceFolder = selectFolder();
            if (!sourceFolder) {
                alert("No folder selected. Operation cancelled.");
                return;
            }
            
            // Import assets
            var results = importAllAssets(sourceFolder);
            
            // Create compositions
            var sequenceComp = createSequenceComp(results);
            var uiComp = createUIComponentsComp(results);
            var slotComp = createSlotMachineComp(results);
            
            // Report results
            var message = "Import Complete!\n\n";
            message += "Imported: " + results.imported.length + " files\n";
            
            if (results.missing.length > 0) {
                message += "\nMissing files (" + results.missing.length + "):\n";
                for (var i = 0; i < Math.min(results.missing.length, 5); i++) {
                    message += "  - " + results.missing[i] + "\n";
                }
                if (results.missing.length > 5) {
                    message += "  ... and " + (results.missing.length - 5) + " more\n";
                }
            }
            
            message += "\nCreated Compositions:\n";
            message += "  - " + sequenceComp.name + " (trade lifecycle)\n";
            message += "  - " + uiComp.name + " (buttons, sliders)\n";
            message += "  - " + slotComp.name + " (slot machine sequence)\n";
            
            message += "\nNext Steps:\n";
            message += "1. Run SlotMachineAnimation.jsx for procedural slot machine\n";
            message += "2. Run HitOneHypeVideo.jsx for full trade animation\n";
            message += "3. Or use imported comps as reference for manual animation";
            
            alert(message);
            
        } catch(e) {
            alert("Error importing assets:\n" + e.toString());
        }
        
        app.endUndoGroup();
    }
    
    main();
    
})();

