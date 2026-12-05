# FlickRate system design — current bundle

```mermaid
flowchart TD
  A[Flutter Android / Web Client] --> B[Local App State]
  B --> C[SharedPreferencesAsync]
  A -->|Optional HTTP| D[Express 5 API]
  D --> E[TMDB API]
  E --> D
  D --> A
```

## Client modules

- `data`: curated fallback catalogue and remote catalogue repository.
- `models`: title and review data contracts, including stable verdict codes.
- `state`: Riverpod app state and local persistence.
- `ui/screens`: home, explore, pulse/analytics, watchlist, profile, detail and review composer.
- `ui/widgets`: glass panels, poster cards, verdict badges and reusable sections.

## Backend boundaries

The backend is a read-only TMDB proxy in this deliverable. TMDB credentials live only in backend environment variables. The API validates search input, applies security headers, CORS allowlisting, request logging and rate limiting. It has no authenticated user-write routes yet.

## Next cloud architecture

When cloud sync is implemented, the target flow is:

1. Flutter signs in using Firebase Authentication.
2. Flutter sends a Firebase ID token to the backend.
3. Backend verifies the token using Firebase Admin SDK and derives the UID from the verified token.
4. Backend validates input with Zod and authorizes ownership.
5. MongoDB stores user-generated content.
6. Backend computes review aggregates with explicit sample counts and time windows.

Do not add unauthenticated cloud write routes or trust client-supplied user IDs.
