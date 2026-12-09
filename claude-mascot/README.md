# Claude Mascot

A desktop mascot made for **Claude Code**, separate from the ChatGPT / Codex pets in the rest of this repository. It uses the same 21 characters but installs into its own folder and follows what Claude is doing.

*Türkçe açıklama aşağıda.*

| Claude Code | Mascot |
| --- | --- |
| You send a prompt, Claude runs tools | Thinking animation |
| Claude asks for permission | Waits with folded hands, plays a sound |
| Claude finishes | Celebrates, plays a sound |
| The request fails (API error) | Sad animation, plays a sound |
| Claude is idle | Idle animation |

## Usage bar

Under the mascot a small bar shows the **context** used in the current Claude Code conversation (tokens) and, on Pro, Max and other claude.ai plans, how much of the **5-hour** and **weekly** usage limits is used and when they reset. With an API key there are no plan limits, so the session cost is shown instead. The data comes from the Claude Code status line, so it updates while you use Claude Code in the terminal; usage in claude.ai chats is not included. If you already had a status line, it keeps showing. Turn the bar off with **Usage bar** in the right-click menu.

## Menu

Right-click the mascot to choose a character, turn **Sound** on or off and turn **Always on top** on or off. Drag it to move it; it remembers the character and the position and comes back on screen if a display is disconnected. To use your own sounds, put `celebrate`, `waiting` or `failed` sound files in the `sounds` folder of the install folder (`.wav` on Windows; `.wav`, `.aiff`, `.mp3` or `.m4a` on macOS).

## Install as a Claude Code plugin (recommended)

In Claude Code, run:

```
/plugin marketplace add yusuft8/sora-chatgpt-pet
/plugin install anime-mascot@sora-mascots
```

Restart Claude Code. The mascot opens by itself when a session starts; there is no exe to launch. The first start installs the characters (on macOS it also builds the app, which needs the Apple Command Line Tools and takes about a minute). The plugin updates with `/plugin update`.

Then run `/anime-mascot:mascot usage-bar` once to turn on the usage bar; a plugin can't add a status line on its own. The same command changes the character, sound and always on top (`/anime-mascot:mascot character Roxy`). If you installed the mascot with the scripts below before, run `/anime-mascot:mascot cleanup` so events don't fire twice.

## Install with a script

### Windows

1. Download and extract the repository ZIP.
2. Run `claude-mascot\Install-Windows.cmd`.
3. Restart Claude Code and open **Claude Mascot** from the desktop or the Start menu.

The installer builds `ClaudeMascot.exe` with the C# compiler included in Windows and installs everything in `%LOCALAPPDATA%\ClaudeMascot`. Claude Code settings are kept and backed up. If the older Anime Mascot companion was installed, its Claude Code hooks are replaced so only one mascot reacts.

### macOS

1. Download and extract the repository ZIP.
2. Double-click `claude-mascot/Install-Mac.command` (or run `bash claude-mascot/Install-Mac.command` in Terminal). If macOS blocks it, right-click it and choose **Open**.
3. Restart Claude Code. The **Claude Mascot** app opens and stays in `~/Applications`.

The app is built on your Mac, so the Apple Command Line Tools are needed; the installer offers to install them. Files go to `~/Library/Application Support/ClaudeMascot`.

---

## Türkçe

**Claude Code** için yapılmış masaüstü maskotu. Depodaki ChatGPT / Codex maskotlarından ayrıdır: aynı 21 karakteri kullanır ama kendi klasörüne kurulur ve Claude'un ne yaptığını takip eder.

- Claude çalışırken düşünür, izin isterken ellerini birleştirip bekler ve ses çalar, iş bitince sevinir ve ses çalar, hata olursa üzülür.
- Sağ tıklayıp karakter seçebilir, **Ses** ve **Hep üstte** seçeneklerini açıp kapatabilirsin. Sürükleyerek taşıyabilirsin; karakteri ve yeri hatırlar, ekran çıkarılırsa geri gelir.
- Altındaki **kullanım çubuğu** Claude Code konuşmasının bağlam doluluğunu (token) ve Pro/Max planlarında 5 saatlik ve haftalık limitin yüzdesini, ne zaman sıfırlanacağını gösterir. API anahtarıyla kullanıyorsan limit yerine oturum maliyetini gösterir. Veri Claude Code'un durum satırından gelir; claude.ai sohbetlerindeki kullanım dahil değildir. Önceden bir durum satırın varsa o da görünmeye devam eder. Sağ tık menüsündeki **Kullanım çubuğu** ile kapatabilirsin.
- Kendi seslerin için kurulum klasöründeki `sounds` klasörüne `celebrate`, `waiting` veya `failed` adlı ses dosyaları koy.

**Claude Code eklentisi olarak (önerilen):** Claude Code'da şunları çalıştır, sonra Claude Code'u yeniden başlat. Maskot her oturum açıldığında kendiliğinden açılır, exe gerekmez.

```
/plugin marketplace add yusuft8/sora-chatgpt-pet
/plugin install anime-mascot@sora-mascots
```

Kullanım çubuğunu açmak için bir kez `/anime-mascot:mascot usage-bar` çalıştır. Karakter, ses ve hep üstte ayarları da aynı komutla değişir. Daha önce betikle kurduysan olaylar iki kez gelmesin diye `/anime-mascot:mascot cleanup` çalıştır.

**Windows:** ZIP'i ayıkla, `claude-mascot\Install-Windows.cmd` dosyasını çalıştır, Claude Code'u yeniden başlat ve masaüstündeki **Claude Mascot** kısayolunu aç. Kurulum `ClaudeMascot.exe` dosyasını Windows'taki C# derleyicisiyle oluşturur.

**macOS:** ZIP'i ayıkla, `claude-mascot/Install-Mac.command` dosyasına çift tıkla (engellenirse sağ tıklayıp **Aç**), sonra Claude Code'u yeniden başlat. Apple Komut Satırı Araçları gerekir; eksikse kurulum yüklemeyi önerir.
