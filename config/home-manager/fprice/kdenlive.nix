_:

{
  # Custom Kdenlive export (render) presets. The file's own header has the full rationale --
  # media-calendar-manager's Kdenlive starter projects are meant to pick one of these by
  # name, so losing this file on a reinstall would silently break that until someone
  # noticed and re-copied it by hand.
  xdg.dataFile."kdenlive/export/youtube-export-presets.xml".source =
    ../../kdenlive/youtube-export-presets.xml;
}
