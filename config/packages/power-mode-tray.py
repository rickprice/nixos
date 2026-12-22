"""Tray icon that switches between the Regular and Recording power modes.

Recording is TLP's "performance" profile and Regular its "balanced" profile
(see config/modules/daw-power.nix). The profile is read and set through tlp-pd's power-profiles-daemon D-Bus interface, so the
icon also follows changes made elsewhere (tlpctl, Plasma's battery applet,
the charger being connected or pulled).
"""

import signal
import sys

from PyQt6.QtCore import QObject, QRectF, Qt, QTimer, pyqtSlot
from PyQt6.QtDBus import (
    QDBusConnection,
    QDBusMessage,
    QDBusPendingCallWatcher,
    QDBusPendingReply,
    QDBusServiceWatcher,
    QDBusVariant,
)
from PyQt6.QtGui import QActionGroup, QColor, QIcon, QPainter, QPen, QPixmap
from PyQt6.QtWidgets import QApplication, QMenu, QSystemTrayIcon

PROFILES_NAME = "org.freedesktop.UPower.PowerProfiles"
PROFILES_PATH = "/org/freedesktop/UPower/PowerProfiles"
PROPERTIES = "org.freedesktop.DBus.Properties"

RECORDING_PROFILE = "performance"
REGULAR_PROFILE = "balanced"


def draw_icon(profile: str | None) -> QIcon:
    """A filled red dot for Recording, a hollow ring for Regular."""
    pixmap = QPixmap(64, 64)
    pixmap.fill(Qt.GlobalColor.transparent)
    painter = QPainter(pixmap)
    painter.setRenderHint(QPainter.RenderHint.Antialiasing)
    if profile == RECORDING_PROFILE:
        painter.setPen(Qt.PenStyle.NoPen)
        painter.setBrush(QColor("#ff3030"))
        painter.drawEllipse(QRectF(6, 6, 52, 52))
    else:
        # Dimmed while tlp-pd isn't answering and the mode is unknown.
        painter.setPen(QPen(QColor("#b0b0b0" if profile else "#505050"), 8))
        painter.drawEllipse(QRectF(12, 12, 40, 40))
    painter.end()
    return QIcon(pixmap)


class PowerModeTray(QObject):
    def __init__(self) -> None:
        super().__init__()
        self.bus = QDBusConnection.systemBus()
        self.profile: str | None = None
        self.pending: set[QDBusPendingCallWatcher] = set()

        self.menu = QMenu()
        group = QActionGroup(self)
        self.regular = self.menu.addAction("Regular")
        self.recording = self.menu.addAction("Recording")
        for action in (self.regular, self.recording):
            action.setCheckable(True)
            group.addAction(action)
        self.regular.triggered.connect(self.set_regular)
        self.recording.triggered.connect(self.set_recording)

        self.tray = QSystemTrayIcon(self)
        self.tray.setContextMenu(self.menu)
        self.tray.activated.connect(self.on_activated)
        self.show_profile(None)
        self.tray.show()

        self.bus.connect(
            PROFILES_NAME,
            PROFILES_PATH,
            PROPERTIES,
            "PropertiesChanged",
            self.on_properties_changed,
        )
        # tlp-pd only signals changes to interfaces that have been read since
        # it started, so read the profile again whenever it (re)appears.
        self.watcher = QDBusServiceWatcher(
            PROFILES_NAME,
            self.bus,
            QDBusServiceWatcher.WatchModeFlag.WatchForOwnerChange,
            self,
        )
        self.watcher.serviceRegistered.connect(self.refresh)
        self.watcher.serviceUnregistered.connect(lambda: self.show_profile(None))
        self.refresh()

    def show_profile(self, profile: str | None) -> None:
        self.profile = profile
        self.tray.setIcon(draw_icon(profile))
        if profile is None:
            self.tray.setToolTip("Power mode unavailable")
        elif profile == RECORDING_PROFILE:
            self.tray.setToolTip("Recording mode: full performance")
        else:
            self.tray.setToolTip("Regular mode: saving power")
        self.recording.setChecked(profile == RECORDING_PROFILE)
        self.regular.setChecked(profile is not None and profile != RECORDING_PROFILE)

    def call(self, message: QDBusMessage, on_reply) -> None:
        """Send message without blocking the UI; on_reply gets the reply."""
        watcher = QDBusPendingCallWatcher(self.bus.asyncCall(message), self)
        self.pending.add(watcher)

        def finished() -> None:
            self.pending.discard(watcher)
            on_reply(QDBusPendingReply(watcher))
            watcher.deleteLater()

        watcher.finished.connect(finished)

    def refresh(self) -> None:
        def on_reply(reply: QDBusPendingReply) -> None:
            if reply.isError():
                print(
                    f"Can't read the profile: {reply.error().message()}", file=sys.stderr
                )
                self.show_profile(None)
            else:
                self.show_profile(reply.value())

        message = QDBusMessage.createMethodCall(
            PROFILES_NAME, PROFILES_PATH, PROPERTIES, "Get"
        )
        message.setArguments([PROFILES_NAME, "ActiveProfile"])
        self.call(message, on_reply)

    @pyqtSlot(QDBusMessage)
    def on_properties_changed(self, message: QDBusMessage) -> None:
        profile = message.arguments()[1].get("ActiveProfile")
        if profile is not None:
            self.show_profile(profile)

    def set_profile(self, profile: str) -> None:
        def on_reply(reply: QDBusPendingReply) -> None:
            # Success is shown by PropertiesChanged, once TLP has applied it.
            if reply.isError():
                error = reply.error().message()
                print(f"Can't set {profile}: {error}", file=sys.stderr)
                self.tray.showMessage("Power mode not changed", error)

        # Clicking a menu entry checks it straight away; put the check marks
        # back to the real state until the change is confirmed.
        self.show_profile(self.profile)
        message = QDBusMessage.createMethodCall(
            PROFILES_NAME, PROFILES_PATH, PROPERTIES, "Set"
        )
        message.setArguments([PROFILES_NAME, "ActiveProfile", QDBusVariant(profile)])
        self.call(message, on_reply)

    def set_recording(self) -> None:
        self.set_profile(RECORDING_PROFILE)

    def set_regular(self) -> None:
        self.set_profile(REGULAR_PROFILE)

    def on_activated(self, reason: QSystemTrayIcon.ActivationReason) -> None:
        if reason == QSystemTrayIcon.ActivationReason.Trigger:
            if self.profile == RECORDING_PROFILE:
                self.set_regular()
            else:
                self.set_recording()


def main() -> int:
    app = QApplication(sys.argv)
    app.setApplicationName("power-mode-tray")
    app.setQuitOnLastWindowClosed(False)
    signal.signal(signal.SIGTERM, lambda *_: app.quit())
    signal.signal(signal.SIGINT, lambda *_: app.quit())
    # Python only runs signal handlers between bytecodes, so wake it up now
    # and then; otherwise `systemctl stop` waits for the timeout.
    wakeup = QTimer()
    wakeup.timeout.connect(lambda: None)
    wakeup.start(1000)
    tray = PowerModeTray()  # noqa: F841 (keeps the tray icon alive)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
