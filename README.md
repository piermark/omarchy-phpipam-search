# phpIPAM Search for Omarchy

[Guida in italiano](README.it.md)

A bar widget for [Omarchy](https://omarchy.org) that searches your
[phpIPAM](https://phpipam.net) as you type: an IP, a name, a description, a MAC
address or a VLAN, without opening the site. It can also connect to what it finds
with SSH or Telnet.

## Use

Click the icon and type at least 2 characters.

| Type | Get |
|---|---|
| `192.0.2.10` | that address; if it is not registered, the subnet it belongs to |
| `192.0.2.` | the addresses and subnets that start like that |
| `switch floor2` | whatever has both words, partial and in any order |
| `00:11:22` | addresses by MAC, with any separator |
| `vlan10` or `vlan 10` | that VLAN and its subnets; a VLAN's name works too |

| Key | Does |
|---|---|
| Up / Down | select |
| Enter | copy the IP |
| Ctrl+Enter | open in phpIPAM |
| Ctrl+S / Ctrl+T | connect with SSH / Telnet, in a terminal |
| Esc | close |

Results show the description, subnet, netmask, range, broadcast, gateway, VLAN,
MAC, device, port, owner, status, last seen, notes and the custom fields of
addresses.

**Gateway**: the address marked as gateway in phpIPAM, or the subnet's custom
field `dhcp_router` if you have one. Without them, **Likely gateway** is a guess:
an address named `gw` or `gateway`, or the first or last address of the subnet
when only one of them is registered with no name or MAC. Check it before relying
on it.

## Requirements

- Omarchy with the Quickshell bar, `python3`, `wl-copy`, `xdg-open`, `ssh`, and
  `telnet` (package `inetutils`) if you use it.
- phpIPAM with the API enabled. Written for and tested on 1.6.

## Install

```bash
omarchy plugin add https://github.com/piermark/omarchy-phpipam-search.git --enable
```

In phpIPAM, under Administration > API, create an app with:

- **App permissions**: Read
- **App security**: Crypt

Then create `~/.config/omarchy/phpipam-bar.env`:

```bash
PHPIPAM_URL="https://phpipam.example.com"
PHPIPAM_APP_ID="omarchy"
PHPIPAM_APP_CODE="paste-app-code-here"
# Optional: allow plain http to a server that has no https (see Security)
# PHPIPAM_ALLOW_HTTP=1
# Optional: always use this SSH user instead of asking
# PHPIPAM_SSH_USER="admin"
```

It holds the app code, so make it readable only by you:

```bash
chmod 600 ~/.config/omarchy/phpipam-bar.env
```

After an update, run `omarchy restart shell` to load the new code.

### Keyboard shortcut

In `~/.config/hypr/bindings.lua`, with a key you have free:

```lua
o.bind("SUPER + ALT + I", "phpIPAM search", { panel = "community.phpipam-search" })
```

## Security

- It only reads: nothing is ever changed in phpIPAM.
- With Crypt, requests are encrypted with the app code, which never crosses the
  network. Replies are not encrypted unless the site uses `https`.
- `PHPIPAM_URL` must therefore use `https`, and the certificate is checked.
  `http://localhost`, `http://127.0.0.1` and `http://[::1]` are accepted. For a
  server that only offers plain http, set `PHPIPAM_ALLOW_HTTP=1` in the same
  file. **Warning:** anyone on the network path can then read or change the
  addresses phpIPAM returns. Use it only on a network you trust.
- A redirect from `https` to plain `http` is not followed.
- A reply that takes longer than 60 seconds in total is stopped, even if the
  server keeps sending data very slowly.
- Data is loaded when you use the panel, never in the background, and kept for 5
  minutes in the session's runtime directory, readable only by you. The button
  next to the field reloads it.
- The other API security modes are not supported.
- If a dated device refuses SSH, the terminal offers a retry with its old, weaker
  algorithms, for that connection only.
- Telnet is not encrypted: passwords cross the network in the clear.

## Troubleshooting

```bash
python3 -I ~/.config/omarchy/plugins/community.phpipam-search/phpipam-search -- 192.0.2.10
```

- *does not know this App ID*: it must match the one in phpIPAM.
- *rejects the code*: the code is wrong, or the app's security is not Crypt.

## Credits

Uses the [phpIPAM](https://github.com/phpipam/phpipam) API. Not affiliated with
the phpIPAM project. The idea of a lookup in the bar came from working on a
Zabbix widget based on [geoweir/zabbix-bar](https://github.com/geoweir/zabbix-bar).

MIT, see [LICENSE](LICENSE).

## Update and remove

```bash
omarchy plugin update community.phpipam-search
omarchy plugin remove community.phpipam-search
```

Its settings stay in `~/.config/omarchy/phpipam-bar.env`, and the last SSH user in `~/.local/state/omarchy/phpipam-ssh-user`; delete them too if you want them gone.
