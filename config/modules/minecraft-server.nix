_:
let
  # Who may join: Minecraft Java username = account UUID. Look the UUID up at
  # https://mcuuid.net (use the "Full UUID", lowercase, with dashes). While this
  # is empty nobody can join, including whoever is playing on this machine.
  # Edit this list rather than using `/whitelist add` in the game: whitelist.json
  # is a read-only link to it, so in-game changes aren't saved.
  players = {
    # SomePlayer = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx";
  };
in
{
  # Private Minecraft Java Edition server. The world lives in
  # /var/lib/minecraft. Everyone has to play the same version as the server
  # (`nix eval /etc/nixos#nixosConfigurations.eric.config.services.minecraft-server.package.version`).
  #
  # Server console: echo "op SomePlayer" | sudo tee /run/minecraft-server.stdin
  # Log:            journalctl -fu minecraft-server
  services.minecraft-server = {
    enable = true;
    # Agrees to Mojang's EULA: https://www.minecraft.net/eula
    eula = true;
    declarative = true;

    # Tailscale only: tailscale0 is a trusted interface (configuration.nix), so
    # the port is reachable there without opening it to the LAN or internet.
    openFirewall = false;

    whitelist = players;
    serverProperties = {
      motd = "Minecraft on eric";
      server-port = 25565;
      max-players = 10;
      # online-mode checks each login with Mojang, so a whitelisted name can't
      # be impersonated. enforce-whitelist also kicks players who are removed.
      online-mode = true;
      white-list = true;
      enforce-whitelist = true;
    };
  };
}
