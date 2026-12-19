{ pkgs, config, ... }:

{
  xdg.configFile."meteo-qt/meteo-qt.conf".text = ''
    [General]
    APPID=30139089f1f08b98e4c16ef46f884148
    CitiesTranslation={}
    City=Midland
    CityList=['Midland_CA_6073363']
    Country=CA
    FontTray="Sans Serif,36,-1,5,50,0,0,0,0,0"
    ID=6073363
    IconsTheme=OpenWeatherMap
    Interval=120
    Proxy=False
    SystemIcons=hicolor
    Toggle_tray_interval=0
    Tray=Temperature
    TrayColor=#000000
    TrayType=temp
    Unit=metric
    Wind_unit=df

    [Logging]
    Level=INFO
  '';

  systemd.user.services.meteo-qt = {
    Unit = {
      Description = "Meteo-Qt weather tray applet";
      After = [
        "graphical-session.target"
        "stalonetray.service"
      ];
      PartOf = [ "graphical-session.target" ];
      StartLimitIntervalSec = 60;
      StartLimitBurst = 5;
      # meteo-qt.conf is read via Qt's QSettings once at startup, from the
      # Nix-store symlink xdg.configFile below creates. Same issue as
      # midi-daemon's X-Restart-Triggers: that symlink gets retargeted on
      # every rebuild, but this already-running process never re-reads it,
      # so without this trigger a settings change silently has no effect
      # until a manual restart.
      "X-Restart-Triggers" = [ config.xdg.configFile."meteo-qt/meteo-qt.conf".source ];
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.meteo-qt}/bin/meteo-qt";
      Restart = "on-failure";
      RestartSec = 2;
      RestartSteps = 4;
      RestartMaxDelaySec = "32s";
      TimeoutStopSec = 10;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
