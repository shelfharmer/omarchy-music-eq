# Music & Equalizer Plugin for Omarchy

Native Quickshell bar widget and popup panel for **Omarchy 4.6+** combining MPRIS media track tracking and seeking with a real-time 10-band PipeWire equalizer and spectrum visualizer.

## Features

- **Native Omarchy UI:** Built directly with Omarchy's Quickshell primitives (`qs.Ui` and `qs.Commons`). Inherits active theme colors, accent highlights, typography, and corner geometry (`Style.cornerRadius`) automatically.
- **Direct MPRIS Integration:** Reads `Quickshell.Services.Mpris` directly to track active playback (including sandboxed Flatpak/Electron clients), display track metadata, and seek through playback.
- **10-Band Equalizer & Presets:** Real-time gain control (`-12 dB` to `+12 dB` across `32 Hz – 16 kHz`) with 8 built-in presets (`Flat`, `Bass`, `Treble`, `Vocal`, `Pop`, `Rock`, `Jazz`, `Classic`) and an instant bypass switch.
- **DSP & Spectrum Visualizer:** Live 24-band spectrum analyzer (`30 FPS`), adaptive Dynamic EQ, Mono downmix, L/R channel swap, and dynamics presets (`Off`, `Balanced`, `Night`).
- **Clean Fallback:** Probes for a compatible PipeWire DSP CLI (`omarchy-dsp` / `serpantinum-audio`) in `PATH`. If unavailable, the DSP/EQ section collapses cleanly while keeping the media overlay active.

## Requirements

- **Omarchy 4.6+** (Quickshell-based shell)
- A compatible PipeWire DSP engine CLI in `PATH` (such as `serpantinum-audio` from `github.com / ilyamiro / serpantinum-audio`) *(optional — required only for the equalizer, DSP modes, and spectrum visualizer)*

## Installation

1. Clone the repository and copy the `music-eq` folder into your user plugins directory:
   ```bash
   git clone https://github.com/shelfharmer/omarchy-music-eq
   mkdir -p ~/.config/omarchy/plugins
   cp -r omarchy-music-eq/music-eq ~/.config/omarchy/plugins/
   ```

2. Add `"custom.music-eq"` to your bar layout in `~/.config/omarchy/shell.json` (for example, inside `centerEnd` or `right`):
   ```json
   {
     "id": "custom.music-eq"
   }
   ```

3. Restart the shell to load the widget:
   (you can skip this part if hot-load or smth is enabled) 
   ```bash                                 
   omarchy shell restart  
   
   ```


## License

MIT
