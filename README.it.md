# phpIPAM Search per Omarchy

[English guide](README.md)

Un widget per la barra di [Omarchy](https://omarchy.org) che cerca nel tuo
[phpIPAM](https://phpipam.net) mentre scrivi: un IP, un nome, una descrizione, un
MAC o una VLAN, senza aprire il sito. Può anche collegarsi a quello che trova con
SSH o Telnet.

## Uso

Clicca l'icona e scrivi almeno 2 caratteri.

| Scrivi | Ottieni |
|---|---|
| `192.0.2.10` | quell'indirizzo; se non è registrato, la subnet a cui appartiene |
| `192.0.2.` | gli indirizzi e le subnet che iniziano così |
| `switch piano2` | ciò che contiene entrambe le parole, anche parziali e in qualsiasi ordine |
| `00:11:22` | gli indirizzi per MAC, con qualsiasi separatore |
| `vlan10` o `vlan 10` | quella VLAN e le sue subnet; funziona anche il nome della VLAN |

| Tasto | Cosa fa |
|---|---|
| Su / Giù | seleziona |
| Invio | copia l'IP |
| Ctrl+Invio | apre in phpIPAM |
| Ctrl+S / Ctrl+T | si collega con SSH / Telnet, in un terminale |
| Esc | chiude |

I risultati mostrano descrizione, subnet, maschera, intervallo, broadcast,
gateway, VLAN, MAC, dispositivo, porta, proprietario, stato, ultima volta visto,
note e i campi personalizzati degli indirizzi.

**Gateway**: è l'indirizzo segnato come gateway in phpIPAM, oppure il campo
personalizzato `dhcp_router` della subnet, se lo hai. Altrimenti **Gateway
probabile** è una deduzione: un indirizzo chiamato `gw` o `gateway`, oppure il
primo o l'ultimo della subnet, quando solo uno dei due è registrato senza nome né
MAC. Verificalo prima di farci affidamento.

## Requisiti

- Omarchy con la barra Quickshell, `python3`, `wl-copy`, `xdg-open`, `ssh` e
  `telnet` (pacchetto `inetutils`) se lo usi.
- phpIPAM con l'API attiva. Scritto e provato sulla 1.6.

## Installazione

```bash
omarchy plugin add https://github.com/piermark/omarchy-phpipam-search.git --enable
```

In phpIPAM, in Administration > API, crea un'app con:

- **App permissions**: Read
- **App security**: Crypt

Poi crea `~/.config/omarchy/phpipam-bar.env`:

```bash
PHPIPAM_URL="https://phpipam.example.com"
PHPIPAM_APP_ID="omarchy"
PHPIPAM_APP_CODE="incolla-qui-il-codice"
# Facoltativo: consenti http in chiaro verso un server senza https (vedi Sicurezza)
# PHPIPAM_ALLOW_HTTP=1
# Facoltativo: usa sempre questo utente SSH invece di chiederlo
# PHPIPAM_SSH_USER="admin"
```

Contiene il codice dell'app, quindi rendilo leggibile solo da te:

```bash
chmod 600 ~/.config/omarchy/phpipam-bar.env
```

Dopo un aggiornamento esegui `omarchy restart shell` per caricare il codice nuovo.

### Scorciatoia da tastiera

In `~/.config/hypr/bindings.lua`, con un tasto libero:

```lua
o.bind("SUPER + ALT + I", "Cerca in phpIPAM", { panel = "community.phpipam-search" })
```

## Sicurezza

- Legge soltanto: in phpIPAM non cambia mai nulla.
- Con Crypt le richieste sono cifrate con il codice dell'app, che non viaggia mai
  sulla rete. Le risposte non sono cifrate, a meno che il sito usi `https`.
- Per questo `PHPIPAM_URL` deve usare `https`, e il certificato viene verificato.
  Sono accettati `http://localhost`, `http://127.0.0.1` e `http://[::1]`. Per un
  server che offre solo http in chiaro, imposta `PHPIPAM_ALLOW_HTTP=1` nello
  stesso file. **Attenzione:** chiunque si trovi sul percorso di rete può allora
  leggere o modificare gli indirizzi restituiti da phpIPAM. Usalo solo su una
  rete di cui ti fidi.
- Un reindirizzamento da `https` a `http` in chiaro non viene seguito.
- Una risposta che impiega più di 60 secondi in tutto viene interrotta, anche se
  il server continua a mandare dati molto lentamente.
- I dati si caricano quando usi il pannello, mai in background, e restano per 5
  minuti nella cartella temporanea della sessione, leggibili solo da te. Il
  pulsante accanto al campo li ricarica.
- Le altre modalità di sicurezza dell'API non sono supportate.
- Se un apparato datato rifiuta SSH, il terminale propone di riprovare con gli
  algoritmi vecchi, più deboli, solo per quel collegamento.
- Telnet non è cifrato: le password viaggiano in chiaro.

## Se qualcosa non va

```bash
python3 -I ~/.config/omarchy/plugins/community.phpipam-search/phpipam-search -- 192.0.2.10
```

- *non conosce questo App ID*: deve essere uguale a quello in phpIPAM.
- *rifiuta il codice*: il codice è sbagliato o la sicurezza dell'app non è Crypt.

## Crediti

Usa l'API di [phpIPAM](https://github.com/phpipam/phpipam). Non è affiliato al
progetto phpIPAM. L'idea di una ricerca nella barra è nata lavorando a un widget
per Zabbix basato su [geoweir/zabbix-bar](https://github.com/geoweir/zabbix-bar).

MIT, vedi [LICENSE](LICENSE).

## Aggiornare e rimuovere

```bash
omarchy plugin update community.phpipam-search
omarchy plugin remove community.phpipam-search
```

Le impostazioni restano in `~/.config/omarchy/phpipam-bar.env` e l'ultimo utente SSH in `~/.local/state/omarchy/phpipam-ssh-user`; cancellali anche se non ti servono più.
