# Media server

A Docker Compose stack for one VM or server that organizes, downloads and plays a media
library. Downloads go through their own VPN, and the web UIs sit behind their own Traefik.

| Service | Address | Purpose | Internet access |
| --- | --- | --- | --- |
| Jellyfin | `jellyfin.example.com`, or port 8096 for TV apps | playback | direct |
| Radarr, Sonarr, Lidarr | `radarr.`, `sonarr.`, `lidarr.` | movies, TV, music | VPN only |
| Bazarr | `bazarr.` | subtitles | VPN only |
| Prowlarr | `prowlarr.` | indexers | VPN only |
| Transmission, SABnzbd | `transmission.`, `sabnzbd.` | downloads | VPN only |
| Tdarr | `tdarr.` | transcoding | direct |
| Traefik | `traefik.` | HTTPS and routing | direct |
| Portainer (profile `admin`) | `portainer.` | container UI | direct |
| Exporters (profile `metrics`) | ports 9387, 19091 | metrics for your Prometheus | none needed |

The web UIs other than Jellyfin answer only to `LAN_SUBNETS`. Traefik's metrics are on port
9351. Don't expose any of these ports to the internet.

## Set up

You need a Linux machine with Docker Engine and the Compose plugin, `/dev/net/tun`, the media
library mounted at `/srv/media`, and DNS records for the names above. If you use other paths,
change them in `.env` and in `media-server.service`.

```sh
sudo git clone https://github.com/gtrummell/gnas-media-server.git /opt/media-server
cd /opt/media-server
sudo cp .env.example .env                                # then review it
sudo install -m 600 /dev/null secrets/protonvpn_wireguard_key
sudoedit secrets/protonvpn_wireguard_key                 # see "VPN" below
# Jellyfin can't create these itself; use PUID and PGID from .env
sudo install -d -o 1000 -g 1000 /srv/media-config /srv/media-config/jellyfin/{config,cache}
sudo make up
sudo make vpn-check                                      # the two addresses must differ
sudo cp media-server.service /etc/systemd/system/
sudo systemctl daemon-reload && sudo systemctl enable --now media-server
```

`make help` lists the other commands. Images are only updated by `make update`, not at boot.

## VPN

[Gluetun](https://github.com/qdm12/gluetun-wiki) runs the tunnel. The apps marked "VPN only"
share its network, and its firewall blocks them whenever the tunnel is down.

**Proton VPN (default).** At <https://account.proton.me/u/0/vpn/WireGuard>, create a WireGuard
configuration with **NAT-PMP (Port Forwarding)** on, and put its `PrivateKey` value in
`secrets/protonvpn_wireguard_key`. Port forwarding needs a paid plan. Create a separate key for
this server; don't reuse one from another device. Keys expire after a year.

Proton assigns a random port, and `scripts/transmission-port.sh` passes it to Transmission. To
check: `docker compose logs gluetun | grep transmission-port`.

**NordVPN (example).** Put the NordLynx private key in `secrets/nordvpn_wireguard_key` and set
`COMPOSE_FILE=compose.yaml:compose.nordvpn.yaml` in `.env`. NordVPN has no port forwarding.

## HTTPS

Traefik uses `fullchain.pem` and `key.pem` in `/srv/media-config/certs`, and falls back to a
self-signed certificate until they exist. Any ACME client can put them there.

## Bring an existing configuration

With the stack stopped, and before its first start, copy each app's old config directory to
`/srv/media-config/<app>`. Library paths saved in the apps must start with `/data`, where the
library is mounted. New versions upgrade the databases, so keep the originals.

- If Jellyfin was set to use a GPU this server lacks, turn hardware acceleration off in its
  playback settings. For an Intel GPU, add `compose.gpu.yaml` to `COMPOSE_FILE`.
- Jellyfin sees the library read-only, so plugins can't save subtitles beside the media.
- If SABnzbd reports "hostname verification failed", add its new name to `host_whitelist`.

## Permissions

The apps run as `PUID:PGID`, which must own the library. If an app can't write, check that first.
