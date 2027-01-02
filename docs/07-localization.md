# Localization

## Languages

FoodStock speaks German, English, Spanish, French, Italian, Japanese, Korean and Dutch: the backend since 1.0.8, the app
from 0.6.0. Everyone chooses the language in the web interface and in the app, also before logging in. There, each
language is listed with a flag and under its own name:
🇩🇪 Deutsch, 🇬🇧 English, 🇪🇸 Español, 🇫🇷 Français, 🇮🇹 Italiano, 🇯🇵 日本語, 🇰🇷 한국어, 🇳🇱 Nederlands.

German is the default and the language in which the texts are written first. **No native speaker has checked the other
translations yet.**

Technical documentation is English only. The changelog and the README of the add-on are German only.

## Where the texts are

| Texts | File |
|---|---|
| Backend: errors, recipe prompt, web interface, sensor names, daily message, log | `backend/foodstock/app/languages/<language>.json` |
| Labels of the add-on options | `backend/foodstock/translations/<language>.yaml` |
| App, from 0.6.0 | ARB files for Flutter's `gen-l10n` |

User-visible strings must not be written into the code. `tests/test_languages.py` reports missing texts, texts that
nobody uses, different placeholders and German texts in the code.

If a text is missing in a language, the English one appears, and if that is missing too, the German one.

### Rules for the files of the backend

-   `{name}` is a placeholder. Every language has the same ones, in any order.
-   A text whose name ends in `_one` replaces the one without this ending if the number in it is 1. Languages without a
    plural leave it out.
-   A text with several lines is a list with one line each.
-   `date` says how a date is written. Possible parts are `{d}`, `{dd}`, `{m}`, `{mm}`, `{yyyy}` and `{month}`, the last
    one together with a list `months`.
-   `flag` is an emoji. Chrome and Edge on Windows show its two letters instead, for example `DE`.
-   `units` translates the default unit `Stück`.

### Add a language

1.  Add its words to the [word list](#word-list).
2.  Copy `app/languages/en.json` to `<language>.json` and `translations/en.yaml` to `<language>.yaml`, and translate them.
3.  Add the language to the option `language` in `config.yaml` and to its description in all files in `translations`.
4.  Run the tests.

The web interface lists the new language by itself.

## Which language is used

-   **Requests:** the header `Accept-Language`, without it German. See [API](05-api.md#language).
-   **Web interface:** what was chosen there last, otherwise the language of the browser, otherwise German.
-   **Home Assistant:** the option `language` of the add-on. It applies to the names of the sensors, the daily message and the log.
    The ids of the sensors, their attributes and the values in them stay the same in every language, because automations
    and dashboards depend on them. Only `friendly_name` and `unit_of_measurement` follow the language.

## Dates

The API always uses ISO dates like `2027-01-02`. Shown to users, this day is written as follows. In English, the month has
a name, because `01/02/2027` is a different day in Britain and in the United States.

| Language | Date |
|---|---|
| German | `02.01.2027` |
| English | `2 Jan 2027` |
| Spanish, French, Italian | `02/01/2027` |
| Japanese | `2027年1月2日` |
| Korean | `2027년 1월 2일` |
| Dutch | `02-01-2027` |

## Units

The product `unit` is a free text. Its default is `Stück`, and this is also what is stored and what the API and the sensors
deliver. Only when it is shown to people, `Stück` is translated: `1 pc`, `2 pcs`. All other units stay as they were entered.

## Data

Nothing in the database is translated: product names, storage locations, reasons. This includes the German reasons that the
server itself writes into the history. Clients can translate the `event` of a transaction instead.

## Error Messages

`detail` is a text for people in the language of the request. Clients must not compare it with anything. For this, every
error has a stable `code`, see [Error Format](05-api.md#error-format).

## Word List

The same thing has the same name everywhere. All languages address people politely: French `vous`, Spanish `usted`,
Dutch `u`, Italian impersonal (`Riprovare`), Japanese `です・ます`, Korean `-습니다` and `-해 주세요`. Buttons are as short as possible.

| German | English | Spanish | French | Italian | Japanese | Korean | Dutch |
|---|---|---|---|---|---|---|---|
| Bestand | stock | existencias | stock | scorte | 在庫 | 재고 | voorraad |
| Einlagern | store | añadir | ranger | riporre | 在庫に追加 | 재고에 추가 | inruimen |
| Auslagern | take out | sacar | sortir | prelevare | 取り出す | 꺼내기 | uithalen |
| MHD | best before date | fecha de caducidad | date de péremption | data di scadenza | 賞味期限 | 소비기한 | houdbaar tot |
| abgelaufen | expired | caducado | périmé | scaduto | 期限切れ | 기한 지남 | over de datum |
| bald ablaufend | expiring soon | caduca pronto | bientôt périmé | in scadenza | 期限間近 | 기한 임박 | bijna over de datum |
| Lagerort | storage location | lugar | emplacement | posto | 保管場所 | 보관 장소 | bewaarplek |
| Sollbestand | minimum stock | existencias mínimas | stock minimum | scorta minima | 最低在庫 | 최소 재고 | minimumvoorraad |
| Idealbestand | ideal stock | existencias ideales | stock idéal | scorta ideale | 理想在庫 | 적정 재고 | ideale voorraad |
| Einkaufsliste | shopping list | lista de la compra | liste de courses | lista della spesa | 買い物リスト | 장보기 목록 | boodschappenlijst |
| Packung | package | paquete | paquet | confezione | パッケージ | 포장 | verpakking |
| Stück | pc, pcs | unidad, unidades | pièce, pièces | pezzo, pezzi | 個 | 개 | stuk, stuks |
| Fehlmenge | shortage | cantidad que falta | quantité manquante | quantità mancante | 不足分 | 부족분 | tekort |
| Korrektur | correction | corrección | correction | correzione | 修正 | 수정 | correctie |
| Wartung | maintenance | mantenimiento | entretien | manutenzione | メンテナンス | 유지 관리 | onderhoud |
| Aufgabe | task | tarea | tâche | attività | 作業 | 작업 | taak |
| fällig | due | pendiente | à faire | da fare | 予定日 | 예정 | aan de beurt |
| erledigt | done | hecho | fait | fatto | 完了 | 완료 | klaar |
| Sitzung | session | sesión | session | sessione | ログイン | 로그인 | sessie |

The German MHD and its counterparts are printed on food as `best before`, `consumo preferente`, `à consommer de préférence
avant`, `da consumarsi preferibilmente entro`, `賞味期限`, `소비기한` and `ten minste houdbaar tot`. Where people usually use a shorter
word, the word list has that one.
