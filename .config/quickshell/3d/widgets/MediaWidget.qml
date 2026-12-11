// widgets/MediaWidget.qml
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris

import ".."
import "../components"
import "../processes"

My3dRectangle {
  id: root

  readonly property var playingPlayer: Mpris.players.values.find(p => p.isPlaying) ?? null
  // Picked with the switcher in the tooltip, or the last player that started
  property var chosenPlayer: null
  // Falls back to a playing player once the chosen one is closed
  readonly property var player: Mpris.players.values.includes(chosenPlayer) ? chosenPlayer : playingPlayer
  readonly property bool paused: !(player?.isPlaying ?? false)

  function cyclePlayer() {
    const players = Mpris.players.values;
    if (players.length === 0) {
      return;
    }
    const index = players.indexOf(root.player);
    root.chosenPlayer = players[(index + 1) % players.length];
  }

  // Follow a player that starts playing unless the chosen one is playing.
  // Deferred, since playingPlayer can change while player is being evaluated.
  function followPlayingPlayer() {
    if (root.playingPlayer && !(root.chosenPlayer?.isPlaying ?? false)) {
      root.chosenPlayer = root.playingPlayer;
    }
  }

  onPlayingPlayerChanged: Qt.callLater(root.followPlayingPlayer)

  // Paused media stays visible, with a pause icon in place of the equalizers
  visible: !!player
  baseColor: Pywal.color4
  pressed: tapHandler.pressed

  // In data so they cover the whole widget, not just the content row
  data: [
    HoverHandler {
      id: hoverHandler

      cursorShape: Qt.PointingHandCursor
    },
    TapHandler {
      id: tapHandler

      acceptedButtons: Qt.LeftButton | Qt.MiddleButton
      onTapped: (eventPoint, button) => {
        if (button === Qt.MiddleButton) {
          if (root.player?.canGoNext) {
            root.player.next();
          }
        } else if (root.player?.canTogglePlaying) {
          root.player.togglePlaying();
        }
      }
    }
  ]

  My3dToolTip {
    id: tip

    visible: hoverHandler.hovered
    interactive: true
    anchorItem: root
    baseColor: Qt.darker(root.baseColor, 2)
    content: Component {
      MediaPopup {
        player: root.player
        baseColor: tip.baseColor
        buttonColor: root.baseColor
        onSwitchPlayer: root.cyclePlayer()
      }
    }
  }

  RowLayout {
    Layout.maximumWidth: 350
    spacing: 8

    Image {
      sourceSize.height: 30
      source: root.player?.trackArtUrl || ""
      visible: source.toString() !== ""
    }
    CavaEqualizer {
      levels: CavaProc.left
      visible: !root.paused
    }
    Text {
      visible: root.paused
      font: Globals.myIconFont
      renderType: Globals.myIconFontRenderType
      text: "\ue034" // pause
    }
    Text {
      Layout.fillWidth: true
      elide: Text.ElideRight
      font: Globals.myFont
      text: [root.player?.trackArtist, root.player?.trackTitle].filter(s => s).join(" - ")
    }
    CavaEqualizer {
      levels: CavaProc.right
      visible: !root.paused
    }
  }
}
