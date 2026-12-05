# API design — current backend

Base path: `/api/v1`

| Method | Path | Purpose | Auth |
|---|---|---|---|
| GET | `/health` | Service and configuration status | No |
| GET | `/catalog/trending` | Merge weekly trending movie and TV results | No |
| GET | `/catalog/search?q={query}&page={page}` | TMDB multi-search, adult content excluded | No |
| GET | `/catalog/movie/:id` | Movie details plus credits and external IDs | No |
| GET | `/catalog/tv/:id` | TV details plus credits and external IDs | No |

## Error format

```json
{
  "error": {
    "code": "TMDB_API_ERROR",
    "message": "A safe message intended for the client."
  }
}
```

## Security note

The read-only catalogue endpoints do not require user authentication. Do not add public review, profile, follow, comment or watchlist write endpoints without Firebase ID-token verification, server-side UID derivation, authorization checks, validation and abuse controls.
