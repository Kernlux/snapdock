import QtQuick
import qs.Commons

// The one place that needs Omarchy's `Translations` type (newer Omarchy shells only). BarWidget.qml loads this file through a Loader,
// so a shell without that type just gets English.
Translations { directory: Qt.resolvedUrl("i18n") }
