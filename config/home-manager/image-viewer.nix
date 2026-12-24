{ lib, pkgs, ... }:

# Default photo viewer for every user on every machine: Loupe (GNOME's image
# viewer, written in Rust). It opens a normal window, scales photos to fit it,
# applies EXIF rotation, and the arrow keys step through the folder. feh stays
# installed for the wallpaper scripts and for PCX, which Loupe cannot open.
{
  home.packages = [ pkgs.loupe ];

  xdg.mimeApps.defaultApplications = lib.genAttrs [
    "image/apng"
    "image/avif"
    "image/bmp"
    "image/gif"
    "image/heic"
    "image/jp2"
    "image/jpeg"
    "image/jpg"
    "image/jxl"
    "image/pjpeg"
    "image/png"
    "image/qoi"
    "image/svg+xml"
    "image/svg+xml-compressed"
    "image/tiff"
    "image/vnd.microsoft.icon"
    "image/webp"
    "image/x-bmp"
    "image/x-dds"
    "image/x-exr"
    "image/x-png"
    "image/x-portable-anymap"
    "image/x-portable-bitmap"
    "image/x-portable-graymap"
    "image/x-portable-pixmap"
    "image/x-tga"
    "image/x-xbitmap"
    "image/x-xpixmap"
  ] (_: "org.gnome.Loupe.desktop");
}
