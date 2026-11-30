# Gestion de Bibliothèque – DevOps CI/CD

Application web simple de gestion de bibliothèque, utilisée pour mettre en place une chaîne CI/CD avec **Git/GitHub**, **Docker** et **Jenkins**.

Fonctionnalités : ajouter un livre (titre, auteur), rechercher par titre ou auteur, le marquer comme emprunté ou disponible, le supprimer.

| Service  | Image                 | Technologie                  | Port local |
|----------|-----------------------|------------------------------|------------|
| Frontend | `library-frontend`    | HTML/CSS/JS + Nginx 1.29     | 3001       |
| Backend  | `library-backend`     | Node.js (22 ou 24) + Express | 8001       |
| Base     | `mongo:7`             | MongoDB 7                    | —          |

```
library-web-app/
├── client/                 Dockerfile multi-stage, nginx.conf, index.html, app.js, style.css
├── server/                 Dockerfile multi-stage, server.js, package.json
├── scripts/
│   ├── smoke.sh            smoke tests PASSED / FAILED (texte + JUnit)
│   └── pipeline-report.sh  rapport de pipeline (statut de chaque stage)
├── jenkins/
│   ├── Jenkinsfile.pr      pipeline 1 : Build & Smoke sur Pull Request
│   ├── Jenkinsfile.dev     pipeline 2 : Build complet sur push (dev)
│   └── Jenkinsfile.release pipeline 3 : Build versionné sur tag vX.Y.Z
└── docker-compose.yml
```

## Lancer avec Docker

```bash
docker compose up -d --build --wait
```

Ouvrir http://localhost:3001. Arrêter avec `docker compose down`.

API : `GET /api/health`, `GET /api/books` (`?q=` pour rechercher), `POST /api/books`, `PUT /api/books/:id`, `DELETE /api/books/:id`.

Variables utiles : `NODE_VERSION` (22 par défaut), `APP_VERSION`, `FRONT_PORT`, `API_PORT`.

## Workflow Git

| Branche     | Rôle                                                        |
|-------------|-------------------------------------------------------------|
| `main`      | production, **protégée** (Pull Request obligatoire, pas de push direct ni de force push) |
| `dev`       | intégration, reçoit les Pull Requests des branches feature  |
| `feature/*` | une branche par fonctionnalité, créée depuis `dev`          |

1. `git switch -c feature/ma-fonctionnalite dev`, commit, push.
2. Pull Request `feature/...` → `dev` : pipeline **Build & Smoke**.
3. Merge dans `dev` : pipeline **Build complet**.
4. Pull Request `dev` → `main`, merge, puis tag `vX.Y.Z` sur `main` : pipeline **Build versionné**.

```bash
git tag -a v1.0.0 -m "Version 1.0.0"
git push origin v1.0.0
```

## Pipelines Jenkins

| Job Jenkins                  | Déclencheur                         | Jenkinsfile                 | Ports (Node 22 / 24) |
|------------------------------|-------------------------------------|-----------------------------|----------------------|
| `1-PR-Build-Smoke`           | ouverture / mise à jour d'une PR    | `jenkins/Jenkinsfile.pr`    | 3122 / 3124          |
| `2-Dev-Build-Complet`        | push sur `dev` (Poll SCM)           | `jenkins/Jenkinsfile.dev`   | 3222 / 3224          |
| `3-Release-Build-Versionne`  | nouveau tag `vX.Y.Z` (Poll SCM)     | `jenkins/Jenkinsfile.release` | 3322 / 3324        |

Chaque pipeline contient 7 stages :

Checkout → Setup → Build → Run (Docker) → Smoke Test → Archive Artifacts → Cleanup

- **Build**, **Run (Docker)** et **Smoke Test** s'exécutent en parallèle pour Node.js 22 et Node.js 24.
- Artefacts archivés : logs de build et d'exécution, résultats smoke (`.txt` + JUnit), rapport de pipeline.
- Le build versionné archive aussi les images Docker (`.tar.gz`), les sources, les notes de version et les sommes SHA-256.

## Smoke tests

```bash
scripts/smoke.sh http://localhost:3001 local
```

Chaque vérification affiche `[PASSED]` ou `[FAILED]`. Le script se termine avec le code 0 si tout est PASSED, 1 sinon.
