# Neon Scripts — site catalogue

Site statique autonome (HTML + CSS + JS, aucune dépendance, aucun serveur obligatoire)
qui rassemble les scripts créés : loaders copiables, code lisible, téléchargements,
miroirs et empreintes SHA-256. Les scripts tiers (ex. Nightfall pour Prison Life)
y sont clairement marqués « Import tiers », avec auteur et lien source.

## Voir le site

- **Double-cliquer sur `index.html`** : tout fonctionne sans serveur (le texte des
  scripts est embarqué dans `data.js`).
- Ou avec un petit serveur local : `npx serve neon-scripts-site`.

## Structure

```
neon-scripts-site/
  index.html      gabarit de la page (hero, stats, cartes, modale de code, footer)
  styles.css      thème néon de Noël (fond translucide, neige, accents par carte)
  app.js          rendu des cartes, copie presse-papiers, recherche, filtres, modale
  data.js         GÉNÉRÉ par build.js (ne pas modifier à la main)
  build.js        génère data.js + files/ depuis manifest.json
  manifest.json   SOURCE DE VÉRITÉ : la liste des scripts et de leurs fichiers
  files/          GÉNÉRÉ : copies téléchargeables des scripts
```

## Ajouter ou mettre à jour un script

1. Créer / modifier le script à la racine du projet (`..`), par exemple `mon-script.luau`
   et son loader `mon-script-loader.luau`.
2. Ajouter (ou mettre à jour) une entrée dans `manifest.json` :

```json
{
  "id": "mon-script",
  "title": "Mon Script",
  "version": "1.0",
  "status": "ready",
  "category": "Script autonome",
  "icon": "🧩",
  "accent": "cyan",
  "badges": ["Xeno", "Studio"],
  "tags": ["Xeno", "Studio", "Autonome"],
  "tagline": "Une phrase de résumé.",
  "description": "Description complète (le `code` entre backticks est stylé).",
  "features": ["Fonction 1", "Fonction 2"],
  "details": [{ "title": "Commandes", "items": ["`cmd on|off` — description"] }],
  "notes": ["Astuce ou limite."],
  "loaderFile": "mon-script-loader.luau",
  "loaderLabel": "Loader Xeno (loadstring)",
  "mirrors": [{ "label": "files.catbox.moe", "url": "https://files.catbox.moe/xxxx.luau" }],
  "files": [{ "file": "mon-script.luau", "label": "Script complet", "note": "À exécuter dans Xeno" }]
}
```

- `loaderFile` : le fichier du loader à copier (bouton « Copier le loader »).
  Le loader n'est pas à répéter dans `files`.
- Sans loader (script serveur, script autonome à coller) : utiliser
  `"copyFile": "mon-script.luau"` et lister le fichier dans `files`.
- `accent` : `cyan`, `red`, `green`, `gold` ou `violet`.
- `tags` : sert aux filtres (`filters` en haut du manifest, + « Tous »).
- `versionPrefix` : remplace le `v` devant la version (ex. `"maj "` pour Nightfall).
- Script tiers : ajouter `"thirdParty": true`, `"author"`, `"authorUrl"` et
  `"sourceUrl"` ; la carte affiche alors « Import tiers », l'auteur et le lien source.
  Ne pas présenter un script tiers comme fait maison.
- Pour une carte « à venir » : `"status": "planned"`, sans fichiers.
3. Reconstruire :

```powershell
cd neon-scripts-site
node build.js
```

`build.js` recopie les fichiers dans `files/`, calcule taille / lignes / SHA-256 et
régénère `data.js`. Il suffit ensuite de rafraîchir `index.html`.

## Déployer en ligne (plus tard)

Le dossier `neon-scripts-site/` est un site statique prêt à publier tel quel
(GitHub Pages, Netlify, Cloudflare Pages…).
