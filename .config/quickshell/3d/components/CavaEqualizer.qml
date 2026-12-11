// components/CavaEqualizer.qml
import QtQuick
import QtQuick.Layouts
import "../helper.js" as Helper

import ".."

// Small bar equalizer drawing one channel of CavaProc's levels (0-1).
Item {
  id: root

  property color barColor: Helper.contrastColor(Pywal.color4, Pywal.background,
                                                Pywal.foreground)
  required property var levels

  implicitHeight: 16
  implicitWidth: 21

  RowLayout {
    anchors.fill: parent
    spacing: 3

    Repeater {
      model: root.levels.length

      Item {
        required property int index

        Layout.fillHeight: true
        Layout.fillWidth: true

        Rectangle {
          anchors.bottom: parent.bottom
          color: root.barColor
          height: Math.max(0.3 * root.height, Math.pow(root.levels[index], 0.6)
                           * root.height)
          radius: 2
          width: parent.width
        }
      }
    }
  }
}
