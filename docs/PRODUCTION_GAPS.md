# Production gaps — do not skip before launch

This repository is a local-first MVP starter. The following capabilities need implementation before treating it as a public, multi-user service:

- Firebase Authentication on mobile and Firebase Admin token verification on the API.
- MongoDB schemas and authorization-aware cloud persistence for users, reviews, watchlists, follows, comments, polls and notifications.
- Community feeds, review likes, comments, discussions and notifications backed by verified identities.
- Moderation, report workflows, spam prevention and content policies.
- Server-side review aggregates that include sample size and calculation period.
- API response caching, pagination and operational metrics.
- Crash reporting and CI tests on Android and web.
- Production signing, privacy policy, Play data-safety declarations and deletion/export flows.
- Official TMDB logo in the app's Credits/About area and confirmation of non-commercial/commercial API terms before distribution.
- A separate Next.js website for indexable public pages and traditional SEO.

The local MVP intentionally avoids pretending that local-only reviews are community reviews or that demo poll sample numbers are live user analytics.
