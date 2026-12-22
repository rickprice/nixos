"""Tray icon that turns daw's recording mode on and off.

Recording is on while the audio apps (audio-apps.target) run. Clicking the icon
starts or stops them, and power follows: full performance while recording,
otherwise TLP's default for the charger being connected or not. `audio-on` and
`audio-off` in a terminal therefore do the same as a click.

The TLP profile is read and set through tlp-pd's power-profiles-daemon D-Bus
interface, which needs no root.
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
from PyQt6.QtGui import QColor, QIcon, QPainter, QPen, QPixmap
from PyQt6.QtWidgets import QApplication, QMenu, QSystemTrayIcon

PROFILES_NAME = "org.freedesktop.UPower.PowerProfiles"
PROFILES_PATH = "/org/freedesktop/UPower/PowerProfiles"
UPOWER_NAME = "org.freedesktop.UPower"
UPOWER_PATH = "/org/freedesktop/UPower"
SYSTEMD_NAME = "org.freedesktop.systemd1"
SYSTEMD_PATH = "/org/freedesktop/systemd1"
SYSTEMD_MANAGER = "org.freedesktop.systemd1.Manager"
AUDIO_APPS_UNIT = "audio-apps.target"
AUDIO_APPS_PATH = "/org/freedesktop/systemd1/unit/audio_2dapps_2etarget"
PROPERTIES = "org.freedesktop.DBus.Properties"

# See config/modules/daw-power.nix. On the charger, full performance is also the
# default when not recording.
PERFORMANCE = "performance"
POWER_SAVING = "balanced"


def draw_icon(recording: bool) -> QIcon:
    """A filled red dot while recording, a hollow grey ring otherwise."""
    color = QColor("#ff3030" if recording else "#b0b0b0")
    pixmap = QPixmap(64, 64)
    pixmap.fill(Qt.GlobalColor.transparent)
    painter = QPainter(pixmap)
    painter.setRenderHint(QPainter.RenderHint.Antialiasing)
    painter.setPen(QPen(color, 8))
    if recording:
        painter.setBrush(color)
    painter.drawEllipse(QRectF(10, 10, 44, 44))
    painter.end()
    return QIcon(pixmap)


def method_call(name: str, path: str, interface: str, method: str, *args):
    message = QDBusMessage.createMethodCall(name, path, interface, method)
    message.setArguments(list(args))
    return message


class PowerModeTray(QObject):
    def __init__(self) -> None:
        super().__init__()
        self.bus = QDBusConnection.systemBus()
        self.session_bus = QDBusConnection.sessionBus()
        self.profile: str | None = None
        self.recording = False
        self.pending: set[QDBusPendingCallWatcher] = set()

        self.menu = QMenu()
        self.toggle_action = self.menu.addAction("")
        self.toggle_action.triggered.connect(self.toggle)

        self.tray = QSystemTrayIcon(self)
        self.tray.setContextMenu(self.menu)
        self.tray.activated.connect(self.on_activated)
        self.update_tray()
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

        self.session_bus.connect(
            SYSTEMD_NAME,
            AUDIO_APPS_PATH,
            PROPERTIES,
            "PropertiesChanged",
            self.on_unit_changed,
        )
        # systemd only sends unit signals once somebody has subscribed.
        self.call(
            self.session_bus,
            method_call(SYSTEMD_NAME, SYSTEMD_PATH, SYSTEMD_MANAGER, "Subscribe"),
        )
        self.refresh_recording()

    def show_profile(self, profile: str | None) -> None:
        self.profile = profile
        self.update_tray()
        # Pulling the charger makes TLP save power; not while recording.
        if self.recording and profile not in (None, PERFORMANCE):
            self.set_profile(PERFORMANCE)

    def update_tray(self) -> None:
        power = {None: "unknown", PERFORMANCE: "full"}.get(self.profile, "saving")
        self.tray.setIcon(draw_icon(self.recording))
        self.tray.setToolTip(
            f"Recording {'on' if self.recording else 'off'}, power: {power}"
        )
        self.toggle_action.setText(
            "Stop recording mode" if self.recording else "Start recording mode"
        )

    def call(
        self,
        bus: QDBusConnection,
        message: QDBusMessage,
        on_success=None,
        on_error=None,
    ) -> None:
        """Send message without blocking the UI."""
        watcher = QDBusPendingCallWatcher(bus.asyncCall(message), self)
        self.pending.add(watcher)

        def finished() -> None:
            self.pending.discard(watcher)
            reply = QDBusPendingReply(watcher)
            if reply.isError():
                error = reply.error().message()
                print(f"{message.member()} failed: {error}", file=sys.stderr)
                if on_error:
                    on_error(error)
            elif on_success:
                on_success(reply)
            watcher.deleteLater()

        watcher.finished.connect(finished)

    def refresh(self) -> None:
        self.call(
            self.bus,
            method_call(
                PROFILES_NAME,
                PROFILES_PATH,
                PROPERTIES,
                "Get",
                PROFILES_NAME,
                "ActiveProfile",
            ),
            lambda reply: self.show_profile(reply.value()),
            lambda _: self.show_profile(None),
        )

    @pyqtSlot(QDBusMessage)
    def on_properties_changed(self, message: QDBusMessage) -> None:
        profile = message.arguments()[1].get("ActiveProfile")
        if profile is not None:
            self.show_profile(profile)

    def refresh_recording(self) -> None:
        self.call(
            self.session_bus,
            method_call(
                SYSTEMD_NAME,
                AUDIO_APPS_PATH,
                PROPERTIES,
                "Get",
                "org.freedesktop.systemd1.Unit",
                "ActiveState",
            ),
            lambda reply: self.show_unit_state(reply.value()),
        )

    @pyqtSlot(QDBusMessage)
    def on_unit_changed(self, message: QDBusMessage) -> None:
        state = message.arguments()[1].get("ActiveState")
        if state is not None:
            self.show_unit_state(state)

    def show_unit_state(self, state: str) -> None:
        was_recording, self.recording = self.recording, state == "active"
        self.update_tray()
        if self.recording and self.profile != PERFORMANCE:
            self.set_profile(PERFORMANCE)
        elif was_recording and not self.recording:
            self.set_default_profile()

    def set_profile(self, profile: str) -> None:
        # Success is shown by PropertiesChanged, once TLP has applied it.
        self.call(
            self.bus,
            method_call(
                PROFILES_NAME,
                PROFILES_PATH,
                PROPERTIES,
                "Set",
                PROFILES_NAME,
                "ActiveProfile",
                QDBusVariant(profile),
            ),
            on_error=lambda e: self.tray.showMessage("Power mode not changed", e),
        )

    def set_default_profile(self) -> None:
        """Go back to what TLP picks for the current power source."""
        self.call(
            self.bus,
            method_call(
                UPOWER_NAME, UPOWER_PATH, PROPERTIES, "Get", UPOWER_NAME, "OnBattery"
            ),
            lambda reply: self.set_profile(
                POWER_SAVING if reply.value() else PERFORMANCE
            ),
        )

    def toggle(self) -> None:
        self.call(
            self.session_bus,
            method_call(
                SYSTEMD_NAME,
                SYSTEMD_PATH,
                SYSTEMD_MANAGER,
                "StopUnit" if self.recording else "StartUnit",
                AUDIO_APPS_UNIT,
                "replace",
            ),
            on_error=lambda e: self.tray.showMessage("Audio apps not changed", e),
        )

    def on_activated(self, reason: QSystemTrayIcon.ActivationReason) -> None:
        if reason == QSystemTrayIcon.ActivationReason.Trigger:
            self.toggle()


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
