{ pkgs, ... }:

{
  systemd.user.services = {
    stalonetray = {
      Unit = {
        Description = "stalonetray system tray";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.stalonetray}/bin/stalonetray --geometry 1x1-0+0 --grow-gravity NE --icon-gravity NE --icon-size 22 --slot-size 22 --kludges force_icons_size --window-type dock --window-strut top --skip-taskbar --sticky --background \"#000000\" --monitor 0";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    nm-applet = {
      Unit = {
        Description = "NetworkManager tray applet";
        After = [
          "graphical-session.target"
          "stalonetray.service"
          "dunst.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.networkmanagerapplet}/bin/nm-applet";
        Restart = "on-failure";
        RestartSec = 2;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    pasystray = {
      Unit = {
        Description = "PulseAudio system tray";
        After = [
          "graphical-session.target"
          "stalonetray.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.pasystray}/bin/pasystray";
        Restart = "on-failure";
        RestartSec = 2;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    udiskie = {
      Unit = {
        Description = "Udiskie automount tray";
        After = [
          "graphical-session.target"
          "stalonetray.service"
          "dunst.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.udiskie}/bin/udiskie --tray";
        Restart = "on-failure";
        RestartSec = 2;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    blueman-applet = {
      Unit = {
        Description = "Blueman Bluetooth manager applet";
        After = [
          "graphical-session.target"
          "stalonetray.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.blueman}/bin/blueman-applet";
        Restart = "on-failure";
        RestartSec = 5;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    system-config-printer-applet = {
      Unit = {
        Description = "system-config-printer tray applet";
        After = [
          "graphical-session.target"
          "stalonetray.service"
          "dunst.service"
        ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.system-config-printer}/bin/system-config-printer-applet";
        Restart = "on-failure";
        RestartSec = 5;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    polkit-gnome-authentication-agent-1 = {
      Unit = {
        Description = "polkit-gnome-authentication-agent-1";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
        StartLimitIntervalSec = 60;
        StartLimitBurst = 5;
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
        Restart = "on-failure";
        RestartSec = 1;
        RestartSteps = 4;
        RestartMaxDelaySec = "32s";
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
