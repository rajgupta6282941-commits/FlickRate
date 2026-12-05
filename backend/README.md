# FlickRate API

Express 5 + TypeScript proxy for TMDB catalogue requests. TMDB credentials stay on the server and are never shipped in the Flutter application.

## Setup (Windows PowerShell)

```powershell
cd backend
Copy-Item .env.example .env
npm install
```

Add your TMDB API Read Access Token to `.env`:

```env
TMDB_API_READ_ACCESS_TOKEN=your_read_access_token
```

Start the API:

```powershell
npm run dev
```

Health check: `http://localhost:4000/api/v1/health`

Endpoints:

- `GET /api/v1/catalog/trending`
- `GET /api/v1/catalog/search?q=interstellar`
- `GET /api/v1/catalog/movie/:tmdbId`
- `GET /api/v1/catalog/tv/:tmdbId`

The current backend is intentionally read-only for the catalogue. Mobile watchlists, reviews, polls and analytics are stored locally on the device in this starter. Do not expose the API publicly as a multi-user review platform until Firebase token verification, authorization, moderation and persistent data routes are implemented.
