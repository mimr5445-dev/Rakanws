package studio.rakan.ws.bridge;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Minimal Godot Android plugin v2. It exposes only a probe; no platform feature is claimed yet. */
public final class RakanAndroidBridge extends GodotPlugin {
    public RakanAndroidBridge(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "RakanAndroidBridge";
    }

    @UsedByGodot
    public String getBridgeVersion() {
        return "0.1.0";
    }
}
