# Legal pages — Pflege- und Build-Hinweise

Dieses Repository enthält eine konsolidierte Rechtliches-Seite:

- `impressum.qmd` — Impressum (§ 5 DDG, § 18 Abs. 2 MStV),
  Datenschutzerklärung und Haftungsausschluss in einem Dokument.

Im Header oben rechts als **Impressum**, im Footer ebenfalls als
einzelner Link inkl. Kontakt. Aliase
(`/datenschutz.html`, `/haftungsausschluss.html`, `/privacy/`,
`/disclaimer/`, …) verweisen auf die konsolidierte Seite.

## Plausible Analytics

Selbst gehostet auf `analytics.hellebo.de` (Server in
Deutschland), eingebunden via `_quarto.yml` →
`format.html.include-in-header`. Cookielos, IP wird nicht
gespeichert.

## Counting pixels

Die Vorschau und der Suchindex enthalten keine Zählbilder. Erst nach den
Prüfungen im Hauptzweig vergleicht der Veröffentlichungsschritt jede
freigegebene Seite mit der geprüften Textfassung. Nur bei Übereinstimmung
wird die zugehörige Bildadresse eingesetzt. Geänderte Texte bleiben bis
zur erneuten Prüfung ohne Bild. Die Datenschutzhinweise stehen im
[Impressum](impressum.qmd#vg-wort).

Ein vollständiger lokaler Build kann mit der lokalen Git-Einstellung
`publication.tutorialStage` eine getrennte Ausgabe vorbereiten. Die
Einstellung verweist auf den absoluten Pfad zum privaten Freigabeskript.
Die Zuordnungstabellen und Zugangsdaten bleiben außerhalb des Projekts.

## CI-Guard

```bash
bash scripts/check-legal-placeholders.sh
```

Scannt das gerenderte `docs/`-Verzeichnis auf
`{{CONTACT_EMAIL_HELLER}}`, `{{CONTACT_EMAIL_LEBOULANGER}}`,
`{{SITE_DOMAIN}}` sowie auf `TODO`/`FIXME` in den
Rechtliches-Seiten und schlägt bei Treffern fehl.
