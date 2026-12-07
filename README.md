# Todo DevOps — Application multi-tiers (Version N)

Application de gestion de tâches servant de support au projet DevOps / CI-CD.
Elle est volontairement découpée en plusieurs briques technologiques distinctes
pour illustrer une architecture multi-tiers conteneurisée.

## Architecture

```
  Navigateur
      │
      ▼
┌───────────────┐   /auth/*   ┌────────────────────┐
│   frontend    │────────────►│   auth-service     │  Node.js / Express
│ React + Nginx │             │  (login, session)  │
│   (port 8081) │   /api/*     └─────────┬──────────┘
│               │────────┐               │ écrit / lit
└───────────────┘        │               ▼
                         │        ┌──────────────┐
                         │        │    Redis     │  sessions déportées
                         │        │  (partagé)   │  clé: session:<sid>
                         │        └──────▲───────┘
                         │               │ lit
                         ▼               │
                 ┌────────────────────┐  │
                 │    task-service    │──┘
                 │  (CRUD tâches)     │  Spring Boot / Java 21
                 └─────────┬──────────┘
                           │
                           ▼
                    ┌──────────────┐
                    │   MongoDB    │  données (users, tasks)
                    └──────────────┘
```

| Brique | Technologie | Rôle |
|---|---|---|
| `frontend` | React (Vite) servi par Nginx | Interface + reverse-proxy vers les 2 back-ends |
| `auth-service` | Node.js / Express | Inscription, connexion, **création des sessions dans Redis** |
| `task-service` | Spring Boot (Java 21) | CRUD des tâches, **validation de session en lisant Redis** |
| `mongo` | MongoDB 4.4 | Persistance (utilisateurs + tâches) |
| `redis` | Redis 7 | Store de session **déporté et partagé** entre les deux back-ends |

### Point clé : la session déportée

L'auth-service (Node) écrit la session dans Redis sous la clé `session:<sid>`
avec une valeur JSON `{"userId": "...", "username": "..."}`. Le task-service
(Spring Boot) relit **exactement la même clé** pour authentifier les appels sur
`/api/tasks`. Deux technologies serveur différentes partagent ainsi un unique
store de session : c'est l'exigence de « gestion de session déportée » du sujet.

## Lancer l'application

Pré-requis : Docker + Docker Compose.

```bash
docker compose up --build
```

Puis ouvrir **http://localhost:8081**.

Créer un compte, se connecter, puis ajouter / cocher / supprimer des tâches.

## Endpoints

**auth-service** (via `/auth`)
- `POST /auth/register` — `{ username, password }`
- `POST /auth/login` — `{ username, password }`
- `POST /auth/logout`
- `GET  /auth/me` — utilisateur de la session courante

**task-service** (via `/api`, nécessite une session valide)
- `GET    /api/tasks`
- `POST   /api/tasks` — `{ title }`
- `PUT    /api/tasks/{id}` — `{ title?, completed? }`
- `DELETE /api/tasks/{id}`

## Modèle de données (Version N)

`Task = { id, userId, title, completed, createdAt }`

> La **version N+1** ajoutera un champ (ex. `priority`) : ce sera l'impact sur
> le modèle de données déclenché en direct par le pipeline CI/CD.

## Déploiement & CI/CD — documentation

- `k8s/` — manifests Kubernetes ; `k8s/bluegreen/` — déploiement Blue/Green.
- `scripts/` — `k8s-deploy.sh` (rolling +
  rollback auto), `bluegreen-switch.sh` / `bluegreen-rollback.sh`.
- `ci/` — chemin docker compose (test de fumée + déploiement/rollback pour la
  variante Pi).

## Développement (hors Docker)

```bash
# Bases
docker compose up mongo redis

# auth-service
cd auth-service && npm install && npm start

# task-service
cd task-service && mvn spring-boot:run

# frontend
cd frontend && npm install && npm run dev   # http://localhost:5173
```
