pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import "../Common/TimezoneData.js" as TimezoneData
import qs.DCommon.Common as DCommon

Item {
    id: root

    property bool vertical: false
    property bool live: visible && enabled
    property string displayMode: "both"
    property bool dateFirst: false
    property bool showTimezone: false
    property bool showSecondaryTime: false
    property int secondaryOffsetMins: 0
    property string secondaryTimezoneText: ""
    property real fontSize: Theme.fontSizeMedium
    property real availableWidth: fontSize * 2
    property color textColor: Theme.surfaceText
    property color dateColor: textColor
    property color separatorColor: Theme.outlineButton
    property color outlineColor: Theme.hostSurface
    property real outlineWidth: Theme.clockOutlineWidth
    property var locale: I18n.locale()
    property date date: systemClock.date

    readonly property var _timeFormatOptions: ({
            "use24HourClock": SettingsData.use24HourClock,
            "showSeconds": SettingsData.showSeconds,
            "padHours12Hour": SettingsData.padHours12Hour,
            "showAmPm": SettingsData.showAmPm,
            "amText": locale?.amText ?? "AM",
            "pmText": locale?.pmText ?? "PM"
        })
    readonly property bool bubble: displayMode === "bubble"
    readonly property string timeText: date.toLocaleTimeString(locale, bubble ? SettingsData.getEffectiveTimeFormat().replace(/^h:/, "hh:") : SettingsData.getEffectiveTimeFormat())
    readonly property string timezoneText: showTimezone ? timeZoneText() : ""
    readonly property string secondaryTimeText: showSecondary ? TimezoneData.formatTimeAtOffset(date, secondaryOffsetMins, _timeFormatOptions) : ""
    readonly property string dateText: date.toLocaleDateString(locale, SettingsData.getEffectiveDateFormat())
    readonly property var timeLines: vertical ? stackedTime() : [timeText]
    readonly property var secondaryTimeLines: showSecondary ? (vertical ? TimezoneData.stackedTimeAtOffset(date, secondaryOffsetMins, _timeFormatOptions) : [secondaryTimeText]) : []
    readonly property var dateLines: vertical ? stackedDate() : [dateText]
    readonly property bool showTime: displayMode !== "date"
    readonly property bool showSecondary: showTime && showSecondaryTime
    readonly property bool showDate: displayMode !== "time" && !bubble
    readonly property bool showSlot2: showTime && (showSecondary || showDate)
    readonly property bool showSlot3: showTime && showSecondary && showDate

    implicitWidth: vertical ? availableWidth : layout.implicitWidth
    implicitHeight: layout.implicitHeight

    function pad(value) {
        return String(value).padStart(2, "0");
    }

    function timeZoneText() {
        return date.toLocaleTimeString(locale, "t").trim();
    }

    function stackedTime() {
        const hours = date.getHours();
        const lines = [pad(SettingsData.use24HourClock ? hours : (hours % 12 || 12)), pad(date.getMinutes())];
        if (SettingsData.showSeconds)
            lines.push(pad(date.getSeconds()));
        if (!SettingsData.use24HourClock && SettingsData.showAmPm)
            lines.push(hours >= 12 ? locale.pmText : locale.amText);
        return lines;
    }

    function stackedDate() {
        const format = locale.dateFormat(Locale.ShortFormat);
        const day = pad(date.getDate());
        const month = pad(date.getMonth() + 1);
        return format.indexOf("d") < format.indexOf("M") ? [day, month] : [month, day];
    }

    component StackedLines: Column {
        id: stack

        property var lines: []
        property color color: root.textColor

        width: root.vertical ? root.availableWidth : implicitWidth

        Repeater {
            model: stack.lines.length

            Row {
                id: line

                required property int index
                readonly property string text: stack.lines[index] ?? ""
                readonly property var cells: root.vertical || root.bubble ? (text.match(/\d|\D+/g) || []) : [text]

                function isDigit(i) {
                    return /^\d$/.test(cells[i] ?? "");
                }

                anchors.horizontalCenter: parent.horizontalCenter
                LayoutMirroring.enabled: false

                Repeater {
                    model: line.cells.length

                    Item {
                        id: cell

                        required property int index
                        readonly property bool pairStart: root.bubble && line.isDigit(index) && line.isDigit(index + 1)
                        readonly property bool pairEnd: root.bubble && line.isDigit(index) && line.isDigit(index - 1)

                        width: glyph.width - (pairStart ? Theme.spacingS : 0)
                        height: glyph.height

                        NumericText {
                            id: glyph

                            text: line.cells[cell.index] ?? ""
                            y: root.bubble && text === ":" ? colonAlign.offset : 0
                            color: cell.pairEnd ? Theme.primary : stack.color
                            fontToken: root.bubble ? DCommon.Fonts.titanOne : "ui"
                            font.pixelSize: root.fontSize

                            Repeater {
                                // Only the digit drawn over its pair partner needs the outline to stay readable
                                model: cell.pairEnd && root.outlineWidth > 0 ? 8 : 0

                                StyledText {
                                    required property int index

                                    x: Math.cos(index * Math.PI / 4) * root.outlineWidth
                                    y: Math.sin(index * Math.PI / 4) * root.outlineWidth
                                    z: -1
                                    width: glyph.width
                                    height: glyph.height
                                    text: glyph.text
                                    font: glyph.font
                                    color: root.outlineColor
                                    renderType: glyph.renderType
                                    renderTypeQuality: glyph.renderTypeQuality
                                    horizontalAlignment: glyph.horizontalAlignment
                                    wrapMode: Text.NoWrap
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component ClockSeparator: Item {
        width: root.vertical ? root.availableWidth : dot.implicitWidth
        height: root.vertical ? Theme.spacingM : root.fontSize

        DDivider {
            visible: root.vertical
            anchors.centerIn: parent
            width: parent.width * 0.6
            color: root.separatorColor
        }

        StyledText {
            id: dot
            visible: !root.vertical
            anchors.centerIn: parent
            text: "•"
            color: root.separatorColor
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    component TimeBlock: Grid {
        id: timeBlock

        property var lines: []
        property string zoneText: ""

        columns: root.vertical ? 1 : (zoneText.length > 0 ? 2 : 1)
        spacing: zoneText.length > 0 ? (root.vertical ? Theme.spacingXXS : Theme.spacingXS) : 0
        verticalItemAlignment: Grid.AlignVCenter
        horizontalItemAlignment: Grid.AlignHCenter

        StackedLines {
            lines: timeBlock.lines
        }

        StyledText {
            visible: timeBlock.zoneText.length > 0
            width: root.vertical ? root.availableWidth : implicitWidth
            text: timeBlock.zoneText
            color: Theme.surfaceVariantText
            font.pixelSize: Math.round(root.fontSize * 0.75)
            horizontalAlignment: root.vertical ? Text.AlignHCenter : Text.AlignLeft
            elide: root.vertical ? Text.ElideRight : Text.ElideNone
        }
    }

    Grid {
        id: layout

        anchors.centerIn: parent
        columns: root.vertical ? 1 : Math.max(1, layout.visibleChildren.length)
        spacing: root.vertical ? 0 : Theme.spacingS
        verticalItemAlignment: Grid.AlignVCenter

        Loader {
            sourceComponent: root.dateFirst && root.showDate || !root.showTime ? dateComponent : timeComponent
        }

        ClockSeparator {
            visible: root.showSlot2
        }

        Loader {
            active: root.showSlot2
            visible: active
            sourceComponent: root.dateFirst && root.showDate ? timeComponent : (root.showSecondary ? secondaryTimeComponent : dateComponent)
        }

        ClockSeparator {
            visible: root.showSlot3
        }

        Loader {
            active: root.showSlot3
            visible: active
            sourceComponent: root.dateFirst ? secondaryTimeComponent : dateComponent
        }
    }

    Component {
        id: timeComponent

        TimeBlock {
            lines: root.timeLines
            zoneText: root.timezoneText
        }
    }

    Component {
        id: secondaryTimeComponent

        TimeBlock {
            lines: root.secondaryTimeLines
            zoneText: root.secondaryTimezoneText
        }
    }

    Component {
        id: dateComponent

        StackedLines {
            lines: root.dateLines
            color: root.dateColor
        }
    }

    // Titan One sits its colon on the baseline; center it on the digits instead
    Loader {
        id: colonAlign

        readonly property real offset: item?.offset ?? 0

        active: root.bubble
        sourceComponent: Item {
            readonly property real offset: Math.round(digit.tightBoundingRect.y + digit.tightBoundingRect.height / 2 - colon.tightBoundingRect.y - colon.tightBoundingRect.height / 2)

            StyledTextMetrics {
                id: digit

                text: "0"
                fontToken: DCommon.Fonts.titanOne
                font.pixelSize: root.fontSize
            }

            StyledTextMetrics {
                id: colon

                text: ":"
                font: digit.font
            }
        }
    }

    SystemClock {
        id: systemClock
        enabled: root.live
        precision: SettingsData.showSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }

    Connections {
        target: SessionService
        function onSessionResumed() {
            systemClock.enabled = false;
            systemClock.enabled = Qt.binding(() => root.live);
        }
    }
}
