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

Right-click the mascot to choose a character, turn **Sound** on or off and turn **Always on top** on or off. Drag it to move it; it remembers the character and the position and comes back on screen if a display is disconnected. To use your own sounds, put `celebrate`, `waiting` or `failed` sound files in the `sounds` folder of the install folder (`.wav` on Windows; `.wav`, `.aiff`, `.mp3` or `.m4a` on macOS).

## Windows

1. Download and extract the repository ZIP.
2. Run `claude-mascot\Install-Windows.cmd`.
3. Restart Claude Code and open **Claude Mascot** from the desktop or the Start menu.

The installer builds `ClaudeMascot.exe` with the C# compiler included in Windows and installs everything in `%LOCALAPPDATA%\ClaudeMascot`. Claude Code settings are kept and backed up. If the older Anime Mascot companion was installed, its Claude Code hooks are replaced so only one mascot reacts.

## macOS

1. Download and extract the repository ZIP.
2. Double-click `claude-mascot/Install-Mac.command` (or run `bash claude-mascot/Install-Mac.command` in Terminal). If macOS blocks it, right-click it and choose **Open**.
3. Restart Claude Code. The **Claude Mascot** app opens and stays in `~/Applications`.

The app is built on your Mac, so the Apple Command Line Tools are needed; the installer offers to install them. Files go to `~/Library/Application Support/ClaudeMascot`.

---

## Türkçe

**Claude Code** için yapılmış masaüstü maskotu. Depodaki ChatGPT / Codex maskotlarından ayrıdır: aynı 21 karakteri kullanır ama kendi klasörüne kurulur ve Claude'un ne yaptığını takip eder.

- Claude çalışırken düşünür, izin isterken ellerini birleştirip bekler ve ses çalar, iş bitince sevinir ve ses çalar, hata olursa üzülür.
- Sağ tıklayıp karakter seçebilir, **Ses** ve **Hep üstte** seçeneklerini açıp kapatabilirsin. Sürükleyerek taşıyabilirsin; karakteri ve yeri hatırlar, ekran çıkarılırsa geri gelir.
- Kendi seslerin için kurulum klasöründeki `sounds` klasörüne `celebrate`, `waiting` veya `failed` adlı ses dosyaları koy.

**Windows:** ZIP'i ayıkla, `claude-mascot\Install-Windows.cmd` dosyasını çalıştır, Claude Code'u yeniden başlat ve masaüstündeki **Claude Mascot** kısayolunu aç. Kurulum `ClaudeMascot.exe` dosyasını Windows'taki C# derleyicisiyle oluşturur.

**macOS:** ZIP'i ayıkla, `claude-mascot/Install-Mac.command` dosyasına çift tıkla (engellenirse sağ tıklayıp **Aç**), sonra Claude Code'u yeniden başlat. Apple Komut Satırı Araçları gerekir; eksikse kurulum yüklemeyi önerir.
