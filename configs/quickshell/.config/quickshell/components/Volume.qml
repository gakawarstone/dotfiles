import Quickshell.Services.Pipewire
import ".."

AudioControl {
    node: Pipewire.defaultAudioSink
    label: "Volume"
    icon: {
        if (muted || volume === 0) return "󰝟";
        if (volume < 0.33) return "󰕿";
        if (volume < 0.66) return "󰖀";
        return "󰕾";
    }
    accentColor: Theme.blue
}
