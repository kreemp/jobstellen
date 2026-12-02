# Jobstellen

[Русский](#русский) · [Deutsch](#deutsch)

## Русский

Jobstellen ищет места для Ausbildung и Praktikum в Германии: город, радиус и
(по желанию) профессия. Результаты собираются в список компаний с вакансиями
и компаний без вакансий для Initiativbewerbung, на списке или на карте.
У каждой компании есть оценка по открытым данным, плюсы и минусы из текста
вакансий и найденные контакты. Приложение работает на Windows 10/11 и Android.

### Источники данных

Никакого ИИ и никаких личных ключей. Только открытые сервисы:

- Bundesagentur für Arbeit — Jobsuche (вакансии и их описания);
- Arbeitnow (дополнительные вакансии);
- OpenStreetMap: Overpass API (компании рядом) и тайлы карты;
- Photon / komoot (поиск городов);
- Wikidata и Wikipedia (чем занимается компания);
- сайт самой компании (страницы Impressum / Kontakt — для контактов);
- GitHub Releases — только по кнопке «Проверить обновления».

### Установка

- **Windows:** запустите `JobstellenSetup.exe`. Установщик не подписан,
  поэтому SmartScreen может предупредить: «Подробнее» → «Выполнить в любом
  случае».
- **Android:** откройте `Jobstellen.apk` и разрешите установку из
  неизвестных источников для приложения, через которое открываете файл.

### Конфиденциальность

Данные (кэш, избранное, заметки, настройки) хранятся только на устройстве.
Запросы идут напрямую к перечисленным выше публичным сервисам — без своего
сервера, аналитики и трекинга. Сеть используется только по вашему действию.

### Сборка

Нужны Flutter SDK (stable), Android SDK, Visual Studio Build Tools
(«Desktop development with C++») и Inno Setup 6. Затем:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_release.ps1
```

Скрипт прогоняет тесты, собирает `dist\Jobstellen.apk` и
`dist\JobstellenSetup.exe`. Версия берётся из `pubspec.yaml` (она должна
совпадать с `appVersion` в `lib/app/config.dart`). Если `ISCC.exe` лежит в
нестандартном месте, укажите путь в переменной окружения `ISCC`.

## Deutsch

Jobstellen sucht Ausbildungs- und Praktikumsplätze in Deutschland: Stadt,
Umkreis und (optional) Beruf. Die Ergebnisse erscheinen als Liste oder Karte
von Firmen mit Stellen sowie Firmen ohne Stellen für eine
Initiativbewerbung. Jede Firma hat eine Bewertung aus offenen Daten, Vor-
und Nachteile aus den Stellentexten und gefundene Kontakte. Die App läuft
unter Windows 10/11 und Android.

### Datenquellen

Keine KI und keine persönlichen Schlüssel. Nur offene Dienste:

- Bundesagentur für Arbeit — Jobsuche (Stellen und Stellentexte);
- Arbeitnow (zusätzliche Stellen);
- OpenStreetMap: Overpass API (Firmen in der Nähe) und Kartenkacheln;
- Photon / komoot (Ortssuche);
- Wikidata und Wikipedia (was die Firma macht);
- die Website der Firma (Impressum / Kontakt — für Kontakte);
- GitHub Releases — nur über „Nach Updates suchen“.

### Installation

- **Windows:** `JobstellenSetup.exe` starten. Der Installer ist nicht
  signiert, daher kann SmartScreen warnen: „Weitere Informationen“ →
  „Trotzdem ausführen“.
- **Android:** `Jobstellen.apk` öffnen und die Installation aus unbekannten
  Quellen für die App erlauben, mit der die Datei geöffnet wird.

### Datenschutz

Alle Daten (Cache, Favoriten, Notizen, Einstellungen) bleiben auf dem Gerät.
Anfragen gehen direkt an die oben genannten öffentlichen Dienste — ohne
eigenen Server, Analyse oder Tracking. Das Netz wird nur auf Ihre Aktion hin
genutzt.

### Build

Benötigt werden Flutter SDK (stable), Android SDK, Visual Studio Build Tools
(„Desktop development with C++“) und Inno Setup 6. Dann:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\build_release.ps1
```

Das Skript führt die Tests aus und erzeugt `dist\Jobstellen.apk` und
`dist\JobstellenSetup.exe`. Die Version stammt aus `pubspec.yaml` (sie muss
mit `appVersion` in `lib/app/config.dart` übereinstimmen). Liegt `ISCC.exe`
an einem anderen Ort, den Pfad in der Umgebungsvariable `ISCC` angeben.
