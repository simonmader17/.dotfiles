// processes/CavaProc.qml
pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// One stereo cava process shared by every bar, running only while some MPRIS
// player is playing. Levels are normalized against a fast-decaying peak,
// since cava's autosens takes ~40 s to raise its sensitivity again after the
// volume is lowered.
Singleton {
  id: root

  readonly property bool active: Mpris.players.values.some(p => p.isPlaying)
  readonly property int barsPerChannel: 3
  // Display order: left channel low -> high, right channel high -> low
  property var left: new Array(barsPerChannel).fill(0)
  readonly property int maxRange: 1000
  // Recent maximum level, as a fraction of maxRange
  property real peak: 0.05
  property var right: new Array(barsPerChannel).fill(0)

  Process {
    id: cava

    command: ["cava", "-p", "/dev/stdin"]
    running: root.active
    stdinEnabled: true

    stdout: SplitParser {
      splitMarker: "\n"

      onRead: line => {
        const parts = line.trim().split(";").filter(s => s.length);
        if (parts.length !== 2 * root.barsPerChannel) {
          return;
        }
        const raw = parts.map(v => parseInt(v) / root.maxRange);
        // Decays ~60 %/s at 60 fps; the floor keeps silence from filling bars
        root.peak = Math.max(Math.max(...raw), root.peak * 0.985, 0.02);
        const levels = raw.map(v => Math.min(1, v / root.peak));
        // cava's stereo output is left high -> low, then right low -> high
        root.left = levels.slice(0, root.barsPerChannel).reverse();
        root.right = levels.slice(root.barsPerChannel).reverse();
      }
    }

    onRunningChanged: {
      if (!running) {
        // Lets the next start receive the config again
        cava.stdinEnabled = true;
        root.left = new Array(root.barsPerChannel).fill(0);
        root.right = new Array(root.barsPerChannel).fill(0);
        root.peak = 0.05;
      }
    }
    onStarted: {
      cava.write("[general]\n" + "bars=" + 2 * root.barsPerChannel + "\n"
                 + "framerate=60\n" + "autosens=1\n" + "[output]\n"
                 + "channels=stereo\n" + "method=raw\n"
                 + "raw_target=/dev/stdout\n" + "data_format=ascii\n"
                 + "ascii_max_range=" + root.maxRange);
      cava.stdinEnabled = false;
    }
  }
}
