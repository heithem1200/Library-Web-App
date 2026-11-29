# Gestion de Bibliothèque – DevOps CI/CD

Application web simple de gestion de bibliothèque, utilisée pour mettre en place un pipeline CI/CD avec **GitHub**, **Docker** et **Jenkins**.

Fonctionnalités : ajouter un livre (titre, auteur), le marquer comme emprunté ou disponible, le supprimer.

| Service  | Conteneur          | Technologie           | Port |
|----------|--------------------|-----------------------|------|
| Frontend | `library-frontend` | HTML/CSS/JS + Nginx   | 3001 |
| Backend  | `library-backend`  | Node.js + Express     | 8001 |
| Base     | `library-mongo`    | MongoDB 7             | —    |

```
library-web-app/
├── client/            Dockerfile, nginx.conf, index.html, app.js, style.css
├── server/            Dockerfile, server.js, package.json
├── docker-compose.yml
└── Jenkinsfile
```

## Lancer avec Docker

```bash
docker compose up -d --build
```

Ouvrir http://localhost:3001. Arrêter avec `docker compose down`.

API : `GET /api/books`, `POST /api/books`, `PUT /api/books/:id`, `DELETE /api/books/:id`, `GET /api/health`.

## Pipeline Jenkins

Checkout → Setup → Build → Run (Docker) → Smoke Test → Archive

1. Nouveau job **Pipeline**.
2. **Build Triggers** → **Poll SCM** → `H/2 * * * *`.
3. **Pipeline script from SCM** → Git → `https://github.com/heithem1200/Library-Web-App.git`, branche `*/master`, script `Jenkinsfile`.
